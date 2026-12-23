#if os(iOS)
import UIKit
import CoreImage
import ImageIO

nonisolated struct ImageSettings: Equatable, Sendable {
    // 相对直角转向后的参考框，左上角为原点。顺时针排列。
    static let full = [CGPoint.zero, CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)]
    var corners = full
    var perspective = false
    var zoom: CGFloat = 1
    var pan = CGPoint.zero
    var tilt = 0.0
    var quarterTurns = 0
    var fitSpan = CGSize(width: 1, height: 1)

    mutating func turnClockwise() {
        let old = corners
        // 左下变左上，保持左上、右上、右下、左下的语义顺序。
        corners = [3, 0, 1, 2].map { CGPoint(x: 1-old[$0].y, y: old[$0].x) }
        pan = CGPoint(x: -pan.y, y: pan.x)
        quarterTurns = (quarterTurns+1) % 4
        let b = bounds
        fitSpan = CGSize(width: max(1, 1-2*b.minX, 2*b.maxX-1),
                         height: max(1, 1-2*b.minY, 2*b.maxY-1))
    }

    mutating func resetPhoto() {
        while quarterTurns != 0 { turnClockwise() }
        tilt = 0
        zoom = 1
        pan = .zero
    }
    var brightness = 0.0
    var contrast = 1.0

    var bounds: CGRect {
        let xs = corners.map(\.x), ys = corners.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    mutating func move(_ index: Int, to location: CGPoint, geometry: CropGeometry, limits: CGRect) {
        // 分轴移动，角点触及一条边后仍可沿边滑动。
        if location.x != corners[index].x {
            moveAxis(index, to: CGPoint(x: location.x, y: corners[index].y), geometry: geometry, limits: limits)
        }
        if location.y != corners[index].y {
            moveAxis(index, to: CGPoint(x: corners[index].x, y: location.y), geometry: geometry, limits: limits)
        }
    }

    private mutating func moveAxis(_ index: Int, to location: CGPoint, geometry: CropGeometry, limits: CGRect) {
        let left = index == 0 || index == 3
        let top = index < 2
        let opposite = corners[(index + 2) % 4]
        let x = left ? max(limits.minX, min(location.x, opposite.x - 0.06)) : min(limits.maxX, max(location.x, opposite.x + 0.06))
        let y = top ? max(limits.minY, min(location.y, opposite.y - 0.06)) : min(limits.maxY, max(location.y, opposite.y + 0.06))
        var candidate = corners
        candidate[index] = CGPoint(x: x, y: y)
        if !perspective {
            candidate[3 - index].x = x
            candidate[index ^ 1].y = y
        }
        candidate = geometry.limited(corners, candidate)
        // 拒绝交叉或近乎共线的四边形。
        for i in 0..<4 {
            let a = candidate[i], b = candidate[(i+1)%4], c = candidate[(i+2)%4]
            guard (b.x-a.x)*(c.y-b.y) - (b.y-a.y)*(c.x-b.x) > 0.002 else { return }
        }
        corners = candidate
    }
}

nonisolated enum IntakeSource: Sendable {
    case album(Data)
    case camera(UIImage)
}

nonisolated struct IntakeDraft: Sendable {
    let source: IntakeSource
    let size: CGSize
    let upright: CGImage
    let settings: ImageSettings
    let output: CGImage
}

// 选区采用当前直角方向下的归一化坐标。照片平移后，坐标可以超出 0...1。
nonisolated struct CropGeometry {
    let size: CGSize
    let imageToCanvas: CGAffineTransform
    let source: CGSize

    init(_ source: CGSize, _ settings: ImageSettings) {
        self.source = source
        let canvas = settings.quarterTurns.isMultiple(of: 2)
            ? source : CGSize(width: source.height, height: source.width)
        size = canvas
        let degrees = CGFloat(settings.quarterTurns * 90) + settings.tilt
        imageToCanvas = CGAffineTransform(translationX: (0.5 + settings.pan.x)*canvas.width,
                                         y: (0.5 - settings.pan.y)*canvas.height)
            .rotated(by: -degrees * .pi / 180)
            .scaledBy(x: settings.zoom, y: settings.zoom)
            .translatedBy(x: -source.width/2, y: -source.height/2)
    }

    // 预览从导出矩阵读取中心、角度和缩放。Core Image 的 y 轴与屏幕相反。
    var center: CGPoint {
        let p = CGPoint(x: source.width/2, y: source.height/2).applying(imageToCanvas)
        return CGPoint(x: p.x, y: size.height-p.y)
    }
    var angle: CGFloat { atan2(-imageToCanvas.b, imageToCanvas.a) }
    var zoom: CGFloat { hypot(imageToCanvas.a, imageToCanvas.b) }

    func local(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }

    func sourcePoint(_ point: CGPoint) -> CGPoint {
        let p = local(point)
        return CGPoint(x: p.x, y: size.height-p.y).applying(imageToCanvas.inverted())
    }

    func inside(_ points: [CGPoint]) -> Bool {
        points.allSatisfy { point in
            let p = sourcePoint(point)
            return p.x >= -0.00001 && p.x <= source.width + 0.00001 &&
                   p.y >= -0.00001 && p.y <= source.height + 0.00001
        }
    }

    // 沿当前拖动方向求与原图边界的交点。单边移动时，两端以先触边的一端为准。
    func limited(_ old: [CGPoint], _ proposed: [CGPoint]) -> [CGPoint] {
        var t: CGFloat = 1
        for (a, b) in zip(old, proposed) where a != b {
            let p = sourcePoint(a), q = sourcePoint(b)
            for (start, end, length) in [(p.x,q.x,source.width), (p.y,q.y,source.height)] {
                if end < -0.00001 && end < start && start >= -0.00001 {
                    t = min(t, max(0, start/(start-end)))
                } else if end > length+0.00001 && end > start && start <= length+0.00001 {
                    t = min(t, max(0, (length-start)/(end-start)))
                }
            }
        }
        if t == 1 { return proposed }
        return zip(old, proposed).map { a, b in
            CGPoint(x: a.x+(b.x-a.x)*t, y: a.y+(b.y-a.y)*t)
        }
    }
}

// 只在转向时更改适配范围。触点拖动与双指手势不改变视口比例。
nonisolated struct CropViewport {
    static let inset: CGFloat = 24
    let size: CGSize
    let offset: CGPoint
    let scale: CGFloat
    let limits: CGRect

    init(area: CGSize, geometry: CropGeometry, span: CGSize) {
        let w = max(1, area.width-2*Self.inset), h = max(1, area.height-2*Self.inset)
        let unit = min(w/(geometry.size.width*span.width), h/(geometry.size.height*span.height))
        scale = unit
        let fitted = CGSize(width: geometry.size.width*unit, height: geometry.size.height*unit)
        size = fitted
        offset = CGPoint(x: (area.width-fitted.width)/2, y: (area.height-fitted.height)/2)
        limits = CGRect(x: (1-w/fitted.width)/2, y: (1-h/fitted.height)/2,
                        width: w/fitted.width, height: h/fitted.height)
    }
}


actor ImageProcessor {
    enum Failure: Error { case decode, crop, perspective }
    private let context = CIContext(options: [.cacheIntermediates: false])

    private func original(_ source: IntakeSource) throws -> CIImage {
        let ci: CIImage
        switch source {
        case .album(let data):
            guard let loaded = CIImage(data: data, options: [.applyOrientationProperty: true]) else { throw Failure.decode }
            ci = loaded
        case .camera(let photo):
            guard let raw = photo.cgImage else { throw Failure.decode }
            let orientation: CGImagePropertyOrientation
            switch photo.imageOrientation {
            case .up: orientation = .up
            case .down: orientation = .down
            case .left: orientation = .left
            case .right: orientation = .right
            case .upMirrored: orientation = .upMirrored
            case .downMirrored: orientation = .downMirrored
            case .leftMirrored: orientation = .leftMirrored
            case .rightMirrored: orientation = .rightMirrored
            @unknown default: throw Failure.decode
            }
            ci = CIImage(cgImage: raw).oriented(orientation)
        }
        guard ci.extent.width > 1, ci.extent.height > 1, ci.extent.isFiniteRect else { throw Failure.decode }
        return ci.transformed(by: .init(translationX: -ci.extent.minX, y: -ci.extent.minY))
    }

    func open(_ source: IntakeSource) throws -> IntakeDraft {
        try Task.checkCancellation()
        let ci = try original(source)
        let size = ci.extent.size
        let ratio = min(1, 1440 / max(size.width, size.height))
        let width = (size.width*ratio).rounded(), height = (size.height*ratio).rounded()
        let thumb = ci.transformed(by: .init(scaleX: width/size.width, y: height/size.height))
        let preview = try raster(thumb, bounds: CGRect(x: 0, y: 0, width: width, height: height))
        return IntakeDraft(source: source, size: size, upright: preview, settings: ImageSettings(), output: preview)
    }

    func render(_ draft: IntakeDraft, settings: ImageSettings, preview: Bool = false) throws -> IntakeDraft {
        try Task.checkCancellation()
        let geometry = CropGeometry(draft.size, settings)
        guard geometry.inside(settings.corners) else { throw Failure.crop }
        let input: CIImage
        if preview {
            let thumb = CIImage(cgImage: draft.upright)
            input = thumb.transformed(by: .init(scaleX: draft.size.width/thumb.extent.width,
                                                 y: draft.size.height/thumb.extent.height))
        } else {
            input = try original(draft.source)
        }
        let w = geometry.size.width, h = geometry.size.height
        var ci = input.transformed(by: geometry.imageToCanvas)
        if settings.perspective {
            let keys = ["inputTopLeft", "inputTopRight", "inputBottomRight", "inputBottomLeft"]
            guard let filter = CIFilter(name: "CIPerspectiveCorrection") else { throw Failure.perspective }
            filter.setValue(ci, forKey: kCIInputImageKey)
            for (key, point) in zip(keys, settings.corners) {
                let p = geometry.local(point)
                filter.setValue(CIVector(x: p.x, y: h-p.y), forKey: key)
            }
            guard let result = filter.outputImage else { throw Failure.perspective }
            ci = result
        } else {
            let b = settings.bounds
            let box = CGRect(x: b.minX*w, y: (1-b.maxY)*h, width: b.width*w, height: b.height*h)
            guard box.width >= 2, box.height >= 2 else { throw Failure.crop }
            ci = ci.cropped(to: box)
        }
        if settings.brightness != 0 || settings.contrast != 1 {
            ci = ci.applyingFilter("CIColorControls", parameters: [
                kCIInputBrightnessKey: settings.brightness, kCIInputContrastKey: settings.contrast
            ])
        }
        try Task.checkCancellation()
        let r = ci.extent
        guard r.isFiniteRect, r.width >= 2, r.height >= 2 else { throw Failure.crop }
        let scale = min(1/settings.zoom, (preview ? 1100 : 4096) / max(r.width, r.height))
        let width = (r.width*scale).rounded(), height = (r.height*scale).rounded()
        let transform = CGAffineTransform(scaleX: width/r.width, y: height/r.height)
            .translatedBy(x: -r.minX, y: -r.minY)
        let output = try raster(ci.transformed(by: transform), bounds: CGRect(x: 0, y: 0, width: width, height: height))
        return IntakeDraft(source: draft.source, size: draft.size, upright: draft.upright, settings: settings, output: output)
    }

    private func raster(_ ci: CIImage, bounds: CGRect? = nil) throws -> CGImage {
        let rect = bounds ?? ci.extent
        guard rect.width >= 2, rect.height >= 2,
              let result = context.createCGImage(ci, from: rect, format: .RGBA8,
                                                 colorSpace: CGColorSpaceCreateDeviceRGB(), deferred: false)
        else { throw Failure.decode }
        return result
    }
}

nonisolated private extension CGRect {
    var isFiniteRect: Bool { width.isFinite && height.isFinite && minX.isFinite && minY.isFinite }
}
#endif
