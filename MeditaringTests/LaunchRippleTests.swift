import Testing
@testable import Meditaring

struct LaunchRippleTests {
    /// The static launch screen shows only the drop, so the first frame must too, or the hand-off jumps.
    @Test func firstFrameIsTheLaunchScreen() {
        let first = LaunchRipple.frame(at: 0)
        #expect(first.drop == LaunchRipple.Piece(offset: LaunchRipple.dropStart))
        #expect(first.splash.opacity == 0)
        #expect(first.gold.opacity == 0)
        #expect(first.outer.opacity == 0)
        #expect(first.dot.opacity == 0)
    }

    /// It ends as the mark on the icon: both rings in place and the dot resting in the gap.
    @Test func endsAsTheMark() {
        let rest = LaunchRipple.rest
        #expect(rest.outer == LaunchRipple.Piece())
        #expect(rest.gold == LaunchRipple.Piece())
        #expect(rest.dot == LaunchRipple.Piece())
        #expect(rest.drop.opacity == 0)
        #expect(rest.splash.opacity < 0.01)
    }

    /// The thought rides on the gap of the spreading outer ring the whole way out.
    @Test func dotRidesTheOuterRingGap() {
        for t in stride(from: 0.8, through: 1.8, by: 0.05) {
            let frame = LaunchRipple.frame(at: t)
            let gap = 50 - 38 * frame.outer.scale
            #expect(abs((12 + frame.dot.offset) - gap) < 1e-9)
        }
    }

    @Test func dropFallsToTheCentreBeforeTheRingsSpread() {
        #expect(LaunchRipple.frame(at: 0.56).drop.offset == 38)
        #expect(LaunchRipple.frame(at: 0.5).gold.opacity == 0)
    }
}
