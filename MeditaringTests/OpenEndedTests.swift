import Testing
@testable import Meditaring

struct OpenEndedTests {
    @Test func storesOpenInItsOwnSlot() {
        #expect(LengthChoice(slot: LengthChoice.openSlot) == .open)
        #expect(LengthChoice.open.slot == LengthChoice.openSlot)
        #expect(LengthChoice.open.minutes(lengths: SitLengths(), custom: 25) == nil)
    }

    @Test func isOfferedOnlyWithoutSeveralFocuses() {
        #expect(LengthChoice.offersOpen(.natural))
        #expect(LengthChoice.offersOpen(.cyclicSigh))
        #expect(LengthChoice.offersOpen(.box))
        #expect(LengthChoice.offersOpen(.openAwareness))
        #expect(!LengthChoice.offersOpen(.bodyScan))
        #expect(!LengthChoice.offersOpen(.lovingKindness))
        #expect(LengthChoice.open.available(for: .bodyScan) == .custom)
        #expect(LengthChoice.open.available(for: .natural) == .open)
        #expect(LengthChoice.preset(2).available(for: .bodyScan) == .preset(2))
    }

    @Test func runsUntilTheLimitWithoutABell() {
        let plan = SessionPlan(minutes: nil, pattern: .cyclicSigh())
        #expect(plan.isOpenEnded)
        #expect(plan.totalDuration >= plan.leadIn + SessionPlan.openEndedLimit)
        // Well past any length that could be picked, the breath still goes on.
        #expect(plan.moment(at: plan.leadIn + 2 * 60 * 60).phase != .finished)
        #expect(plan.moment(at: plan.totalDuration).phase == .finished)
    }

    @Test func unpacedKeepsGoing() {
        let plan = SessionPlan(minutes: nil, pattern: nil, focuses: 1)
        #expect(plan.moment(at: plan.leadIn + 4000).phase == .focus)
        #expect(plan.sitSeconds(elapsed: 1234) == 1234)
    }

    @Test func hasNoMidwayReminderNorOvertime() {
        let plan = SessionPlan(minutes: nil, pattern: nil, continuesAfterBell: true, reminder: true)
        #expect(plan.reminderAt == nil)
        #expect(!plan.continuesAfterBell)
    }

    @Test func neverSkipsAhead() {
        let plan = SessionPlan(minutes: nil, pattern: nil)
        #expect(FastFinish.startAt(minutes: nil, plan: plan, secondsLeft: 5) == 0)
    }
}
