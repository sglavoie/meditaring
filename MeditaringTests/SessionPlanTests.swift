import Testing
@testable import Meditaring

struct SessionPlanTests {
    let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh())

    @Test func roundsUpToWholeBreaths() {
        #expect(plan.cycles == 30)
        #expect(SessionPlan(minutes: 3, pattern: .cyclicSigh(exhale: 7)).cycles == 17)
        #expect(plan.totalDuration == plan.leadIn + 300)
    }

    @Test func walksThroughTheCyclicSigh() {
        let start = plan.leadIn
        #expect(plan.moment(at: 1).phase == .settling)
        #expect(plan.moment(at: start + 0.5).phase == .inhale)
        #expect(plan.moment(at: start + 3.5).phase == .topUp)
        #expect(plan.moment(at: start + 5).phase == .exhale)
        let second = plan.moment(at: start + 10.2)
        #expect(second.phase == .inhale && second.cycleIndex == 1)
        #expect(abs(second.progress - 0.2 / 3) < 1e-9)
    }

    @Test func progressIsWithinThePhase() {
        let moment = plan.moment(at: plan.leadIn + 4 + 3)
        #expect(moment.phase == .exhale)
        #expect(abs(moment.progress - 0.5) < 1e-9)
    }

    @Test func finishesAfterTheLastExhale() {
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .exhale)
        #expect(plan.moment(at: plan.totalDuration - 0.01).cycleIndex == 29)
        #expect(plan.moment(at: plan.totalDuration) == BreathMoment(phase: .finished, cycleIndex: 30, progress: 1))
    }
}

struct NaturalPlanTests {
    let plan = SessionPlan(minutes: 5, pattern: SessionMode.natural.pattern())

    @Test func lastsExactlyTheChosenLength() {
        #expect(plan.pattern == nil)
        #expect(plan.cycles == 0)
        #expect(plan.totalDuration == plan.leadIn + 300)
    }

    @Test func isOpenBreathingAfterTheLeadIn() {
        #expect(plan.moment(at: 1).phase == .settling)
        let middle = plan.moment(at: plan.leadIn + 150)
        #expect(middle.phase == .open && middle.cycleIndex == 0)
        #expect(abs(middle.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: plan.totalDuration).phase == .finished)
    }
}

struct SessionModeTests {
    @Test func naturalIsTheDefaultAndUnpaced() {
        #expect(SessionMode.default == .natural)
        #expect(SessionMode.natural.pattern() == nil)
        #expect(SessionMode.cyclicSigh.pattern() == .cyclicSigh())
    }
}

struct BoxPlanTests {
    @Test func walksTheFourSidesInOrder() {
        let timing = BoxTiming(inhale: 4, holdIn: 2, exhale: 6, holdOut: 3)
        let plan = SessionPlan(minutes: 1, pattern: SessionMode.box.pattern(box: timing))
        let start = plan.leadIn
        #expect(plan.cycles == 4) // 60 s / 15 s
        #expect(plan.moment(at: start + 1).phase == .inhale)
        #expect(plan.moment(at: start + 5).phase == .holdIn)
        #expect(plan.moment(at: start + 7).phase == .exhale)
        let empty = plan.moment(at: start + 13.5)
        #expect(empty.phase == .holdOut && abs(empty.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: start + 15).cycleIndex == 1)
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .holdOut)
    }

    @Test func skipsHoldsSetToZero() {
        let pattern = BreathPattern.box(BoxTiming(inhale: 4, holdIn: 0, exhale: 4, holdOut: 0))
        #expect(pattern.steps.map(\.phase) == [.inhale, .exhale])
        #expect(pattern.cycle == 8)
    }

    @Test func storesAsTextAndRejectsBadValues() {
        let timing = BoxTiming(inhale: 5, holdIn: 0, exhale: 7, holdOut: 2)
        #expect(BoxTiming(rawValue: timing.rawValue) == timing)
        #expect(BoxTiming(rawValue: "4,4,4") == nil)
        #expect(BoxTiming(rawValue: "1,4,4,4") == nil) // a breath under 2 s
        #expect(BoxTiming(rawValue: "4,4,4,-1") == nil)
    }

    @Test func onlyBoxRecordsATiming() {
        let timing = BoxTiming(inhale: 5, holdIn: 0, exhale: 7, holdOut: 2)
        #expect(SessionMode.box.timing(box: timing) == "5,0,7,2")
        #expect(SessionMode.box.timingLabel("5,0,7,2") == "5 · 0 · 7 · 2 s")
        #expect(SessionMode.natural.timing(box: timing) == nil)
        #expect(SessionMode.cyclicSigh.timing(box: timing) == nil)
    }
}

struct CatchLogTests {
    @Test func ignoresPressesTooCloseTogether() {
        var log = CatchLog()
        let recorded = [10, 10.3, 11].map { log.record(at: $0) }
        #expect(recorded == [true, false, true])
        #expect(log.offsets == [10, 11])
    }

    @Test func fewerReturnsKeepsTheEarliest() {
        #expect(CatchLog.adjusted([30, 10, 20], to: 2, duration: 60) == [10, 20])
        #expect(CatchLog.adjusted([10, 20], to: 0, duration: 60) == [])
        #expect(CatchLog.adjusted([10, 20], to: 2, duration: 60) == [10, 20])
    }

    @Test func addedReturnsFillTheWidestGaps() {
        #expect(CatchLog.adjusted([], to: 1, duration: 60) == [30])
        #expect(CatchLog.adjusted([], to: 3, duration: 80) == [20, 40, 60])
        // The gap after 10 is the widest, then the one before it is.
        #expect(CatchLog.adjusted([10], to: 2, duration: 100) == [10, 55])
        #expect(CatchLog.adjusted([10], to: 3, duration: 100) == [10, 32.5, 55])
    }
}

struct OvertimePlanTests {
    let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh(), continuesAfterBell: true)

    @Test func carriesOnUnpacedAfterTheBell() {
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .exhale)
        #expect(plan.moment(at: plan.totalDuration) == BreathMoment(phase: .overtime, cycleIndex: 30, progress: 0))
        #expect(plan.moment(at: plan.totalDuration + 600).phase == .overtime)
    }

    @Test func countsTheExtraTimeInTheSit() {
        let sat = plan.sitSeconds(elapsed: plan.totalDuration + 240)
        #expect(sat == plan.totalDuration + 240)
        #expect(plan.extraSeconds(sitSeconds: sat) == 240)
        #expect(plan.extraSeconds(sitSeconds: 100) == 0)
    }

    @Test func stopsCountingAtTheLimit() {
        let sat = plan.sitSeconds(elapsed: plan.totalDuration + SessionPlan.overtimeLimit + 50)
        #expect(plan.extraSeconds(sitSeconds: sat) == SessionPlan.overtimeLimit)
    }

    @Test func aSitThatEndsAtTheBellHasNoExtraTime() {
        let plain = SessionPlan(minutes: 5, pattern: .cyclicSigh())
        let sat = plain.sitSeconds(elapsed: plain.totalDuration + 3)
        #expect(sat == plain.totalDuration)
        #expect(plain.extraSeconds(sitSeconds: sat) == 0)
    }
}
