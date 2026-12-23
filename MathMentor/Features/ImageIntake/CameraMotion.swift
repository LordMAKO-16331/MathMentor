#if os(iOS)
import CoreMotion
import Foundation

struct CameraSample {
    let time: TimeInterval
    let gravityX, gravityY: Double
    let acceleration, rotation: Double
}

@MainActor protocol CameraMotionSource: AnyObject {
    func start() -> Bool
    func stop()
    var latest: CameraSample? { get }
}

@MainActor final class DeviceMotionSource: CameraMotionSource {
    private let manager = CMMotionManager()

    func start() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        guard manager.isDeviceMotionAvailable else { return false }
        manager.deviceMotionUpdateInterval = 1.0 / 20
        manager.startDeviceMotionUpdates(using: .xArbitraryZVertical)
        return true
        #endif
    }

    func stop() { manager.stopDeviceMotionUpdates() }

    var latest: CameraSample? {
        guard let data = manager.deviceMotion else { return nil }
        let a = data.userAcceleration
        let r = data.rotationRate
        return CameraSample(time: data.timestamp, gravityX: data.gravity.x, gravityY: data.gravity.y,
                            acceleration: hypot(hypot(a.x, a.y), a.z),
                            rotation: hypot(hypot(r.x, r.y), r.z))
    }
}

struct CameraGuide: Equatable {
    enum State { case steady, tilted, moving }
    let state: State
    let x, y: Double
}

// 重力在屏幕平面的投影仅表示手机姿态。运动优先，回稳使用较低阈值。
struct MotionFilter {
    private var x = 0.0, y = 0.0, motion = 0.0
    private var moving = false, tilted = false
    private var count = 0

    mutating func read(_ sample: CameraSample) -> CameraGuide? {
        let weight = count == 0 ? 1.0 : 0.35
        x += weight * (sample.gravityX - x)
        y += weight * (sample.gravityY - y)
        let strength = max(sample.acceleration / 0.075, sample.rotation / 0.45)
        motion += (count == 0 ? 1 : 0.4) * (min(strength, 4) - motion)
        moving = motion > (moving ? 0.48 : 1)
        tilted = hypot(x, y) > (tilted ? 0.14 : 0.22)
        count += 1
        guard count >= 3 else { return nil }
        return CameraGuide(state: moving ? .moving : (tilted ? .tilted : .steady), x: x, y: y)
    }
}

@MainActor final class CameraMotion {
    private let source: any CameraMotionSource
    private var filter = MotionFilter()
    private(set) var running = false
    private var lastTime: TimeInterval?
    private var guide: CameraGuide?

    init(source: any CameraMotionSource) { self.source = source }

    func update(visible: Bool, active: Bool) {
        if visible && active {
            if !running { running = source.start() }
        } else {
            if running { source.stop() }
            running = false
            reset()
        }
    }

    private func reset() {
        filter = MotionFilter()
        lastTime = nil
        guide = nil
    }

    func poll(now: TimeInterval) -> CameraGuide? {
        guard running else { return nil }
        guard let sample = source.latest, sample.time <= now, now - sample.time <= 0.6,
              sample.gravityX.isFinite, sample.gravityY.isFinite,
              sample.acceleration.isFinite, sample.rotation.isFinite else {
            reset()
            return nil
        }
        if let lastTime, sample.time <= lastTime { return guide }
        lastTime = sample.time
        guide = filter.read(sample)
        return guide
    }
}
#endif
