import Testing
@testable import Meditaring

struct PauseLogTests {
    @Test func recordsWhereAndHowLongEachPauseLasted() {
        var log = PauseLog()
        let began = log.begin(at: 120, cause: .you, now: 130)
        #expect(began)
        #expect(log.isPaused)
        #expect(log.current(now: 170) == 40)
        log.end(now: 190)
        #expect(!log.isPaused)
        #expect(log.pauses == [SitPause(offset: 120, seconds: 60, cause: .you)])

        log.begin(at: 300, cause: .interruption, now: 400)
        log.end(now: 700)
        #expect(log.pauses.count == 2)
        #expect(log.totalSeconds == 360)
    }

    @Test func dropsAPauseTooShortToBeAnInterruption() {
        var log = PauseLog()
        log.begin(at: 60, cause: .you, now: 60)
        log.end(now: 60 + PauseLog.accidentalSeconds - 0.1)
        #expect(log.pauses.isEmpty)

        log.begin(at: 60, cause: .you, now: 100)
        log.end(now: 100 + PauseLog.accidentalSeconds)
        #expect(log.pauses.count == 1)
    }

    @Test func ignoresAPauseWhileAlreadyPaused() {
        var log = PauseLog()
        log.begin(at: 60, cause: .you, now: 60)
        let again = log.begin(at: 60, cause: .interruption, now: 70)
        #expect(!again)
        log.end(now: 90)
        #expect(log.pauses == [SitPause(offset: 60, seconds: 30, cause: .you)])
    }

    @Test func keepsTheOpenPauseUpToDateForSaving() {
        var log = PauseLog()
        log.begin(at: 10, cause: .headphones, now: 20)
        log.update(now: 32)
        #expect(log.pauses == [SitPause(offset: 10, seconds: 12, cause: .headphones)])
        #expect(log.current(now: 32) == 12)
    }

    @Test func endingWhenNotPausedChangesNothing() {
        var log = PauseLog()
        log.end(now: 50)
        log.update(now: 50)
        #expect(log.pauses.isEmpty && log.current(now: 50) == 0)
    }

    @Test func readsAsALine() {
        #expect(Format.pauses([]) == nil)
        #expect(Format.pauses([SitPause(offset: 0, seconds: 40, cause: .you)]) == "Paused once for 40 sec")
        #expect(Format.pauses([SitPause(offset: 0, seconds: 300, cause: .you),
                               SitPause(offset: 60, seconds: 420, cause: .interruption)])
                == "Paused 2 times for 12 minutes in all")
    }

    @Test func unknownCausesReadAsYours() {
        #expect(PauseCause(stored: "something-new") == .you)
        #expect(PauseCause(stored: "headphones") == .headphones)
    }
}
