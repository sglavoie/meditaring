import CoreGraphics
import Testing
@testable import Meditaring

struct SliceDepthTests {
    let side = 300.0

    // MARK: The edge

    @Test func theEdgeAlwaysShowsBelowTheFace() {
        let level = SliceDepth.edge(lean: .zero, side: side)
        #expect(level.width == 0 && level.height > 2)
        // Held flatter than ever, still a sliver of edge.
        #expect(SliceDepth.edge(lean: CGPoint(x: 0, y: -1), side: side).height > 0)
    }

    @Test func leaningShowsMoreOfTheRaisedSide() {
        // Right side down: the eye has moved left of the slice, so its left edge shows.
        #expect(SliceDepth.edge(lean: CGPoint(x: 1, y: 0), side: side).width < 0)
        #expect(SliceDepth.edge(lean: CGPoint(x: -1, y: 0), side: side).width > 0)
        // Top tipped back: more of the near edge.
        #expect(SliceDepth.edge(lean: CGPoint(x: 0, y: 1), side: side).height
            > SliceDepth.edge(lean: .zero, side: side).height)
    }

    @Test func theEdgeStaysThin() {
        let most = SliceDepth.edge(lean: CGPoint(x: 1, y: 1), side: side)
        #expect(abs(most.width) <= side * 0.02 && most.height <= side * 0.04)
    }

    // MARK: The shadow

    @Test func theShadowFallsAwayFromTheLight() {
        let morning = SliceDepth.shadow(from: (x: 0.12, y: 0.42), lean: .zero, side: side)
        let evening = SliceDepth.shadow(from: (x: 0.88, y: 0.42), lean: .zero, side: side)
        #expect(morning.offset.width > 0 && evening.offset.width < 0)
        // At noon it lies under the slice, a little towards the foot.
        let noon = SliceDepth.shadow(from: (x: 0.5, y: 0.18), lean: .zero, side: side)
        #expect(abs(noon.offset.width) < 0.001 && noon.offset.height > 0)
    }

    @Test func aLowSunCastsALongerSofterShadow() {
        let low = SliceDepth.shadow(from: (x: 0.12, y: 0.42), lean: .zero, side: side)
        let high = SliceDepth.shadow(from: (x: 0.5, y: 0.3), lean: .zero, side: side)
        let reach = { (s: CGSize) in (s.width * s.width + s.height * s.height).squareRoot() }
        #expect(reach(low.offset) > reach(high.offset))
        #expect(low.radius > high.radius)
        #expect(low.opacity < high.opacity)
    }

    // MARK: Feeling the rings

    @Test func widerStretchesOfTimeAreFeltFirmer() {
        func ring(_ kind: TreeRing.Kind, _ span: TreeRing.Span) -> TreeRing {
            TreeRing(kind: kind, span: span, inner: 1, outer: 2, seed: 1)
        }
        let dormant = RingFeel.intensity(of: ring(.dormant, .sit))
        let sit = RingFeel.intensity(of: ring(.growth, .sit))
        let month = RingFeel.intensity(of: ring(.growth, .month))
        let year = RingFeel.intensity(of: ring(.growth, .year))
        #expect(dormant < sit && sit < month && month < year)
        #expect(year <= 1)
    }
}
