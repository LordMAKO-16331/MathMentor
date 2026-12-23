#if os(iOS)
import UIKit

@MainActor final class CameraGuideOverlay: UIView {
    private let motion: CameraMotion
    private let badge = UIView()
    private let label = UILabel()
    private let ring = UIView()
    private let dot = UIView()
    private var polling: Task<Void, Never>?
    private var finished = false

    init(frame: CGRect, source: any CameraMotionSource) {
        motion = CameraMotion(source: source)
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        badge.backgroundColor = UIColor.black.withAlphaComponent(0.72)
        badge.layer.cornerRadius = 19
        badge.isHidden = true
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        ring.layer.cornerRadius = 12
        ring.layer.borderWidth = 1
        ring.layer.borderColor = UIColor.white.cgColor
        dot.layer.cornerRadius = 3
        addSubview(badge)
        badge.addSubview(label)
        badge.addSubview(ring)
        ring.addSubview(dot)
    }

    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        badge.frame = CGRect(x: bounds.midX - 93, y: bounds.height * 0.23, width: 186, height: 38)
        label.frame = CGRect(x: 41, y: 0, width: 138, height: 38)
        ring.frame = CGRect(x: 10, y: 7, width: 24, height: 24)
        dot.bounds = CGRect(x: 0, y: 0, width: 6, height: 6)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        stop()
        guard !finished, let scene = window?.windowScene else { return }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(resume), name: UIScene.didActivateNotification, object: scene)
        center.addObserver(self, selector: #selector(pause), name: UIScene.willDeactivateNotification, object: scene)
        center.addObserver(self, selector: #selector(pause), name: UIScene.didEnterBackgroundNotification, object: scene)
        resume()
    }

    func finish() {
        finished = true
        stop()
    }

    private func stop() {
        NotificationCenter.default.removeObserver(self)
        pause()
    }

    @objc private func pause() {
        polling?.cancel()
        polling = nil
        motion.update(visible: window != nil && !finished, active: false)
        badge.isHidden = true
    }

    @objc private func resume() {
        guard !finished, polling == nil, window?.windowScene?.activationState == .foregroundActive else { return }
        motion.update(visible: true, active: true)
        guard motion.running else { return }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                self?.refresh()
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            }
        }
    }

    private func refresh() {
        guard let guide = motion.poll(now: ProcessInfo.processInfo.systemUptime) else {
            badge.isHidden = true
            return
        }
        badge.isHidden = false
        let color: UIColor = guide.state == .steady ? .systemGreen : .systemYellow
        label.textColor = color
        dot.backgroundColor = color
        ring.isHidden = guide.state == .moving
        switch guide.state {
        case .moving: label.text = "请稳住手机"
        case .tilted: label.text = "手机倾斜 · 仅参考"
        case .steady: label.text = "稳定 · 水平参考"
        }
        var x = guide.x
        var y = -guide.y
        switch window?.windowScene?.interfaceOrientation {
        case .landscapeLeft: (x, y) = (y, -x)
        case .landscapeRight: (x, y) = (-y, x)
        case .portraitUpsideDown: (x, y) = (-x, -y)
        default: break
        }
        let scale = 9 / max(0.25, hypot(x, y))
        dot.center = CGPoint(x: 12 + x * scale, y: 12 + y * scale)
    }
}
#endif
