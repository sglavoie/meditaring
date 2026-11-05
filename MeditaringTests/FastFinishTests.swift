import Testing
@testable import Meditaring

struct FastFinishTests {
    @Test func startsAThreeMinuteSitJustBeforeItsEnd() {
        let plan = SessionPlan(minutes: 3, pattern: .cyclicSigh())
        let start = FastFinish.startAt(minutes: 3, plan: plan, secondsLeft: 5)
        #expect(start == plan.totalDuration - 5)
        #expect(plan.moment(at: start).phase != .finished)
    }

    @Test func leavesOtherLengthsAndRealBuildsAlone() {
        let plan = SessionPlan(minutes: 5, pattern: nil)
        #expect(FastFinish.startAt(minutes: 5, plan: plan, secondsLeft: 5) == 0)
        #expect(FastFinish.startAt(minutes: 3, plan: SessionPlan(minutes: 3, pattern: nil), secondsLeft: nil) == 0)
    }

    @Test func voiceClockStartsWhereTheSitDoes() {
        let plan = SessionPlan(minutes: 3, pattern: .cyclicSigh())
        let clock = AudioClock(sampleRate: 48_000)
        _ = CueVoice(plan: plan, clock: clock, startAt: 180)
        #expect(clock.elapsed == 180)
    }
}
