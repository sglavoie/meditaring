import Testing
@testable import Meditaring

struct SessionPlanTests {
    let plan = SessionPlan(minutes: 5, mode: .cyclicSigh)

    @Test func roundsUpToWholeBreaths() {
        #expect(plan.cycles == 30)
        #expect(SessionPlan(minutes: 3, pattern: BreathPattern(inhale: 3, topUp: 1, exhale: 7)).cycles == 17)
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
    let plan = SessionPlan(minutes: 5, mode: .natural)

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
        #expect(SessionMode.natural.pattern == nil)
        #expect(SessionMode.cyclicSigh.pattern == BreathPattern())
    }
}

struct CatchLogTests {
    @Test func ignoresPressesTooCloseTogether() {
        var log = CatchLog()
        let recorded = [10, 10.3, 11].map { log.record(at: $0) }
        #expect(recorded == [true, false, true])
        #expect(log.offsets == [10, 11])
    }
}
