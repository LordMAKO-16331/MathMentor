#if os(iOS)
import SwiftUI
import UIKit

struct CropSurface: View {
    let draft: IntakeDraft
    @Binding var settings: ImageSettings
    let record: (ImageSettings) -> Void
    @Binding var active: Bool

    var body: some View {
        GeometryReader { proxy in
            let g = CropGeometry(draft.size, settings)
            let area = proxy.size
            let viewport = CropViewport(area: area, geometry: g, span: settings.fitSpan)
            let scale = viewport.scale
            let size = viewport.size
            let offset = viewport.offset
            let points = settings.corners.map { p in
                CGPoint(x: offset.x + p.x*size.width, y: offset.y + p.y*size.height)
            }
            let outline = Path { path in
                path.addLines(points)
                path.closeSubpath()
            }
            ZStack {
                Image(decorative: draft.upright, scale: 1, orientation: .up)
                    .resizable()
                    .frame(width: draft.size.width*scale, height: draft.size.height*scale)
                    .brightness(settings.brightness)
                    .contrast(settings.contrast)
                    .overlay(Rectangle().stroke(.white.opacity(0.9), lineWidth: 1))
                    .scaleEffect(g.zoom)
                    .rotationEffect(.radians(g.angle))
                    .position(x: offset.x + g.center.x*scale,
                              y: offset.y + g.center.y*scale)
                Path { mask in
                    mask.addRect(CGRect(origin: .zero, size: area))
                    mask.addPath(outline)
                }.fill(.black.opacity(0.46), style: FillStyle(eoFill: true))
                outline.stroke(.black.opacity(0.55), lineWidth: 4)
                outline.stroke(g.inside(settings.corners) ? Color.white : .red, lineWidth: 2)
                ForEach(0..<4, id: \.self) { index in
                    handle(index, size: size).position(points[index])
                }
                if !settings.perspective {
                    ForEach(0..<4, id: \.self) { edge in
                        let a = points[edge], b = points[(edge+1)%4]
                        handle(edge + 4, size: size)
                            .position(x: (a.x+b.x)/2, y: (a.y+b.y)/2)
                    }
                }
            }
            .frame(width: area.width, height: area.height)
            .clipped().allowsHitTesting(false)
            .overlay {
                TouchLayer(viewport: viewport, source: draft.size, points: points, settings: $settings, record: record, active: $active)
            }.contentShape(Rectangle())
        }
    }


    private func handle(_ index: Int, size: CGSize) -> some View {
        let corner = index < 4
        let horizontal = index.isMultiple(of: 2)
        return Capsule().fill(.white)
            .frame(width: corner ? 18 : (horizontal ? 28 : 12),
                   height: corner ? 18 : (horizontal ? 12 : 28))
            .overlay(Capsule().stroke(AppTheme.action, lineWidth: 3))
            .frame(width: 44, height: 44).contentShape(Rectangle())
    }
}

// 同一个触点序列只记录一次历史。触点数量改变时重新取基准，避免图片跳动。
private struct TouchLayer: UIViewRepresentable {
    let viewport: CropViewport
    let source: CGSize
    let points: [CGPoint]
    @Binding var settings: ImageSettings
    let record: (ImageSettings) -> Void
    @Binding var active: Bool

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.isMultipleTouchEnabled = true
        view.clipsToBounds = true
        view.isAccessibilityElement = true
        view.accessibilityLabel = "图片裁剪画布"
        view.accessibilityIdentifier = "crop.canvas"
        return view
    }

    func updateUIView(_ uiView: TouchView, context: Context) { uiView.layerState = self; uiView.accessibilityValue = String(format:"%.1f",settings.zoom) }

    final class TouchView: UIView {
        var layerState: TouchLayer?
        private var fingers: [UITouch] = []
        private var last: [CGPoint] = []
        private var original: ImageSettings?
        private var current = ImageSettings()
        private var handle: Int?
        private var hadPair = false

        private func locations() -> [CGPoint] { fingers.prefix(2).map { $0.location(in: self) } }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let state = layerState else { return }
            if fingers.isEmpty {
                original = state.settings
                current = state.settings
                state.active = true
                hadPair = false
                handle = nil
            }
            fingers.append(contentsOf: touches)
            last = locations()
            if fingers.count >= 2 {
                hadPair = true
                handle = nil
            } else if let p = last.first {
                var targets = state.points
                if !current.perspective {
                    for i in 0..<4 {
                        let a = state.points[i], b = state.points[(i+1)%4]
                        targets.append(CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2))
                    }
                }
                var distance: CGFloat = 22
                for (i, point) in targets.enumerated() {
                    let d = hypot(p.x-point.x, p.y-point.y)
                    if d <= distance { distance = d; handle = i }
                }
            }
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let state = layerState, !last.isEmpty else { return }
            let next = locations()
            let w = state.viewport.size.width, h = state.viewport.size.height
            guard next.count == last.count, w > 0, h > 0 else { return }
            defer { last = next }
            if next.count == 2 {
                let a = last[0], b = last[1], p = next[0], q = next[1]
                let oldLength = hypot(b.x-a.x, b.y-a.y), length = hypot(q.x-p.x, q.y-p.y)
                guard min(length, oldLength) > 2 else { return }
                let zoom = min(12, max(0.2, current.zoom * length/oldLength))
                let ratio = zoom/current.zoom
                let angle = atan2(q.y-p.y,q.x-p.x) - atan2(b.y-a.y,b.x-a.x)
                // 将上一帧的照片中心绕旧中点变换，再平移到新的双指中点。
                let x = bounds.midX + current.pan.x*w - (a.x+b.x)/2
                let y = bounds.midY + current.pan.y*h - (a.y+b.y)/2
                let dx = (p.x+q.x)/2 - bounds.midX + ratio*(x*cos(angle)-y*sin(angle))
                let dy = (p.y+q.y)/2 - bounds.midY + ratio*(x*sin(angle)+y*cos(angle))
                current.pan = CGPoint(x: dx/w, y: dy/h)
                current.zoom = zoom
                current.tilt += atan2(sin(angle),cos(angle)) * 180 / .pi
            } else if !hadPair {
                let dx = (next[0].x-last[0].x)/w, dy = (next[0].y-last[0].y)/h
                if let handle {
                    let i = handle % 4
                    var point = current.corners[i]
                    if handle < 4 || !handle.isMultiple(of: 2) { point.x += dx }
                    if handle < 4 || handle.isMultiple(of: 2) { point.y += dy }
                    let geometry = CropGeometry(state.source, current)
                    current.move(i, to: point, geometry: geometry, limits: state.viewport.limits)
                } else {
                    current.pan.x += dx
                    current.pan.y += dy
                }
            }
            state.settings = current
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            touchesMoved(touches, with: event)
            fingers.removeAll { touches.contains($0) }
            last = locations()
            if fingers.isEmpty {
                if let original, current != original { layerState?.record(original) }
                original = nil
                layerState?.active = false
            }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let original { layerState?.settings = original }
            fingers.removeAll()
            last = []
            original = nil
            layerState?.active = false
        }
    }
}
#endif
