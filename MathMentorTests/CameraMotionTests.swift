#if os(iOS)
import Testing
import UIKit
@testable import MathMentor

@MainActor private final class SampleSource: CameraMotionSource {
    var latest: CameraSample?
    var available = true
    var starts = 0
    var stops = 0
    func start() -> Bool { starts += 1; return available }
    func stop() { stops += 1 }
}

@MainActor struct CameraMotionTests {
    @Test func lifecycle() {
        let source = SampleSource()
        let service = CameraMotion(source: source)
        service.update(visible: false, active: true)
        #expect(source.starts == 0)
        service.update(visible: true, active: true)
        service.update(visible: true, active: true)
        #expect(service.running && source.starts == 1)
        service.update(visible: true, active: false)
        #expect(!service.running && source.stops == 1)
        service.update(visible: true, active: true)
        #expect(source.starts == 2)
        service.update(visible: false, active: true)
        service.update(visible: false, active: false)
        #expect(source.stops == 2 && !service.running)
    }

    @Test func tiltShakeAndRecovery() {
        var filter = MotionFilter()
        func feed(_ x: Double, _ a: Double, _ r: Double, times: Int) -> CameraGuide.State? {
            var last: CameraGuide.State?
            for i in 0..<times {
                last = filter.read(CameraSample(time: Double(i), gravityX: x, gravityY: 0,
                                                acceleration: a, rotation: r))?.state
            }
            return last
        }
        #expect(feed(0, 0, 0, times: 2) == nil)
        #expect(feed(0, 0, 0, times: 3) == .steady)
        #expect(feed(0.35, 0, 0, times: 1) == .steady)
        #expect(feed(0.35, 0, 0, times: 8) == .tilted)
        #expect(feed(0.18, 0, 0, times: 10) == .tilted)
        #expect(feed(0.4, 0.2, 0, times: 5) == .moving)
        #expect(feed(0, 0, 0, times: 1) == .moving)
        #expect(feed(0, 0, 0, times: 10) == .steady)
        #expect(feed(0, 0, 1.2, times: 4) == .moving)
        #expect(feed(0, 0, 0, times: 10) == .steady)
    }

    @Test func staleAndUnavailable() {
        let fake = SampleSource()
        let service = CameraMotion(source: fake)
        fake.available = false
        service.update(visible: true, active: true)
        #expect(!service.running)
        fake.available = true
        service.update(visible: true, active: true)
        #expect(service.poll(now: 1) == nil)
        for i in 1...3 {
            fake.latest = CameraSample(time: Double(i), gravityX: 0, gravityY: 0, acceleration: 0, rotation: 0)
            _ = service.poll(now: Double(i))
        }
        #expect(service.poll(now: 3.1)?.state == .steady)
        #expect(service.poll(now: 3.8) == nil)
        service.update(visible: false, active: false)
        service.update(visible: true, active: true)
        #expect(service.poll(now: 4) == nil)
        fake.latest = CameraSample(time: 4, gravityX: .nan, gravityY: 0, acceleration: 0, rotation: 0)
        #expect(service.poll(now: 4) == nil)
    }

    @Test func overlayCannotInterceptShutter() {
        let fake = SampleSource()
        let overlay = CameraGuideOverlay(frame: CGRect(x: 0, y: 0, width: 390, height: 844), source: fake)
        #expect(!overlay.isUserInteractionEnabled)
        #expect(overlay.hitTest(CGPoint(x: 195, y: 200), with: nil) == nil)
        overlay.finish()
        #expect(fake.starts == 0)
        #if targetEnvironment(simulator)
        #expect(!DeviceMotionSource().start())
        #endif
    }
}
#endif
