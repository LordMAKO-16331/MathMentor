#if os(iOS)
import CoreGraphics
import Testing
@testable import MathMentor

struct CropGeometryTests {
    private let source = CGSize(width: 1600, height: 900)

    @Test func landscapeFullSelection() {
        var s = ImageSettings()
        s.turnClockwise()
        let g = CropGeometry(source, s)
        #expect(g.size == CGSize(width: 900, height: 1600))
        #expect(g.inside(s.corners))
        #expect(s.corners == ImageSettings.full)
        let view = CropViewport(area: CGSize(width: 390, height: 560), geometry: g, span: s.fitSpan)
        #expect(view.offset.x >= 23.99 && view.offset.y >= 23.99)
    }

    @Test func offCenterSelectionAndFourTurns() {
        var s = ImageSettings()
        s.corners = ImageSettings.full.map { CGPoint(x: 0.08 + $0.x*0.45, y: 0.23 + $0.y*0.61) }
        let start = s
        let before = CropGeometry(source, s)
        s.turnClockwise()
        let after = CropGeometry(source, s)
        #expect(abs(s.bounds.width*after.size.width - start.bounds.height*source.height) < 0.001)
        #expect(abs(s.bounds.height*after.size.height - start.bounds.width*source.width) < 0.001)
        for i in 0..<4 {
            let p = before.sourcePoint(start.corners[i])
            let q = after.sourcePoint(s.corners[(i+1)%4])
            #expect(abs(p.x-q.x) < 0.001 && abs(p.y-q.y) < 0.001)
        }
        for _ in 0..<3 { s.turnClockwise() }
        #expect(s.quarterTurns == 0)
        for (a,b) in zip(start.corners,s.corners) {
            #expect(abs(a.x-b.x) < 0.000001 && abs(a.y-b.y) < 0.000001)
        }
    }

    @Test func edgesFollowMovedPhoto() {
        for turn in 0...1 {
            var s = ImageSettings()
            if turn == 1 { s.turnClockwise() }
            s.zoom = 0.6
            s.pan = CGPoint(x: 0.08, y: -0.1)
            s.corners = ImageSettings.full.map { CGPoint(x: 0.4+$0.x*0.2, y: 0.3+$0.y*0.2) }
            let g = CropGeometry(source, s)
            let limits = CropViewport(area: CGSize(width: 390, height: 560), geometry: g, span: s.fitSpan).limits
            for i in 0..<4 {
                var p = s.corners[i]
                if i.isMultiple(of: 2) { p.y = i == 0 ? -1 : 2 }
                else { p.x = i == 1 ? 2 : -1 }
                s.move(i, to: p, geometry: g, limits: limits)
            }
            #expect(g.inside(s.corners))
            #expect(abs(s.bounds.minX-0.28) < 0.000001 && abs(s.bounds.maxX-0.88) < 0.000001)
            #expect(abs(s.bounds.minY-0.10) < 0.000001 && abs(s.bounds.maxY-0.70) < 0.000001)
        }
    }

    @Test func zoomedEdgeBeyondInitialFrame() {
        var s = ImageSettings()
        s.zoom = 1.4
        let g = CropGeometry(source, s)
        let limits = CropViewport(area: CGSize(width: 390, height: 560), geometry: g, span: s.fitSpan).limits
        s.move(2, to: CGPoint(x: 1, y: 2), geometry: g, limits: limits)
        #expect(abs(s.bounds.maxY-1.2) < 0.000001)
        #expect(g.inside(s.corners))
    }

    @Test func combinedTransformAndUndoSnapshot() {
        var s = ImageSettings()
        s.zoom = 2.5
        s.pan = CGPoint(x: 0.08, y: -0.03)
        s.tilt = 34
        let saved = s
        let before = CropGeometry(source, s)
        s.turnClockwise()
        let after = CropGeometry(source, s)
        for i in 0..<4 {
            let a = before.sourcePoint(saved.corners[i])
            let b = after.sourcePoint(s.corners[(i+1)%4])
            #expect(abs(a.x-b.x) < 0.001 && abs(a.y-b.y) < 0.001)
        }
        s = saved
        #expect(CropGeometry(source, s).imageToCanvas == before.imageToCanvas)
    }
}
#endif
