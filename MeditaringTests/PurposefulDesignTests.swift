import Foundation
import Testing
@testable import Meditaring

/// The rules from Design/PRINCIPLES.md that can be held to in code: one voice under the tree, a
/// tree breathing at its page's breath, a paced sit handing the breath back, and a key to the wood
/// with one of everything on it.
struct PurposefulDesignTests {
    // MARK: One line under the tree

    @Test func aTappedGroupIsAnsweredFirst() {
        let line = TreeLine.pick(highlight: "Box · 3 sits", welcome: "A new ring starts today.",
                                 settled: "September has settled into the heartwood.", hint: .tapRing, totals: "12 sits")
        #expect(line == .highlight("Box · 3 sits"))
    }

    @Test func aWelcomeHoldsTheLineOverAMergeAndAHint() {
        let line = TreeLine.pick(highlight: nil, welcome: "A new ring starts today.",
                                 settled: "September has settled into the heartwood.", hint: .tapRing, totals: "12 sits")
        #expect(line == .welcome("A new ring starts today."))
        #expect(line.isGreeting)
        #expect(!TreeLine.hasRoom(highlight: nil, welcome: "A new ring starts today."))
    }

    @Test func aMergeComesBeforeAHintAndAHintBeforeTheTotals() {
        #expect(TreeLine.pick(highlight: nil, welcome: nil, settled: "September has settled into the heartwood.",
                              hint: .replay, totals: "12 sits") == .settled("September has settled into the heartwood."))
        let hint = TreeLine.pick(highlight: nil, welcome: nil, settled: nil, hint: .replay, totals: "12 sits")
        #expect(hint == .hint(.replay))
        #expect(hint.text == TreeHint.replay.line)
        #expect(TreeLine.pick(highlight: nil, welcome: nil, settled: nil, hint: nil, totals: "12 sits") == .totals("12 sits"))
        #expect(TreeLine.hasRoom(highlight: nil, welcome: nil))
    }

    // MARK: The tree breathes at its page's breath

    @Test func aSighsTreeSwellsThroughBothInhalesAndSettlesThroughTheExhale() {
        let steps = TreeBreath.steps(mode: .cyclicSigh, sigh: SighTiming(inhale: 4, exhale: 8), box: BoxTiming())
        #expect(steps.map(\.seconds) == [4, 1, 8])
        #expect(steps[0].scale > 1 && steps[0].scale < steps[1].scale)
        #expect(steps[1].scale == TreeBreath.swell)
        #expect(steps[2].scale == 1)
    }

    @Test func aBoxsHoldsHoldStill() {
        let steps = TreeBreath.steps(mode: .box, sigh: SighTiming(), box: BoxTiming(inhale: 4, holdIn: 3, exhale: 5, holdOut: 2))
        #expect(steps.map(\.seconds) == [4, 3, 5, 2])
        #expect(steps[0].scale == TreeBreath.swell && steps[1].scale == TreeBreath.swell)
        #expect(steps[2].scale == 1 && steps[3].scale == 1)
    }

    @Test func unpacedTreesFollowTheSigh() {
        let sigh = SighTiming(inhale: 5, exhale: 10)
        #expect(TreeBreath.steps(mode: nil, sigh: sigh, box: BoxTiming()).map(\.seconds) == [5, 1, 10])
        #expect(TreeBreath.steps(mode: .bodyScan, sigh: sigh, box: BoxTiming()).map(\.seconds) == [5, 1, 10])
    }

    // MARK: A paced sit hands the breath back before the bell

    @Test func theBreathIsCuedFullyUntilTheReleaseThenFadesToTheBell() {
        let plan = SessionPlan(minutes: 10, pattern: .cyclicSigh())
        #expect(plan.releaseDuration == SessionPlan.releaseSeconds)
        let start = plan.totalDuration - plan.releaseDuration
        #expect(plan.breathCue(at: plan.leadIn) == 1)
        #expect(plan.breathCue(at: start - 1) == 1)
        let midway = plan.breathCue(at: start + plan.releaseDuration / 2)
        #expect(abs(midway - 0.5) < 0.001)
        #expect(plan.breathCue(at: start + 10) > plan.breathCue(at: start + 40))
        #expect(plan.breathCue(at: plan.totalDuration) == 0)
    }

    @Test func aShortSitIsStillMostlyPaced() {
        let plan = SessionPlan(minutes: 1, pattern: .cyclicSigh())
        #expect(plan.releaseDuration == plan.breathingDuration * SessionPlan.releaseShare)
    }

    @Test func onlyAPacedSitWithABellLetsGo() {
        #expect(SessionPlan(minutes: 10, pattern: nil).releaseDuration == 0)
        #expect(SessionPlan(minutes: nil, pattern: .cyclicSigh()).releaseDuration == 0)
        let open = SessionPlan(minutes: nil, pattern: .cyclicSigh())
        #expect(open.breathCue(at: open.totalDuration - 1) == 1)
    }

    @Test func aSitCarryingOnPastTheBellStillLetsGoBeforeIt() {
        let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh(), continuesAfterBell: true)
        #expect(plan.breathCue(at: plan.totalDuration - 1) < 0.01)
    }

    // MARK: The key to the wood

    @Test func theSpecimenShowsOneOfEverything() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 10))!
        let specimen = SpecimenTree(now: now, calendar: calendar)
        #expect(specimen.features.map(\.id) == SpecimenTree.Feature.ID.allCases)
        let rings = specimen.data.rings
        for feature in specimen.features where feature.id != .woods {
            #expect(feature.ring.map(rings.indices.contains) == true, "\(feature.id)")
        }
        let ring = { (id: SpecimenTree.Feature.ID) in rings[specimen.features.first { $0.id == id }!.ring!] }
        #expect(ring(.carved).note == SpecimenTree.carvedWord)
        #expect(ring(.gap).kind == .dormant)
        #expect(ring(.year).span == .year)
        #expect(!ring(.knot).knots.isEmpty)
    }

    @Test func theSpecimenIsTheSameTreeEachTime() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        #expect(SpecimenTree(now: now).data == SpecimenTree(now: now).data)
    }
}
