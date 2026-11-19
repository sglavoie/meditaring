import Foundation
import Testing
@testable import Meditaring

/// What the home screen decides, worked out from sits, dates and settings without a view.
struct HomeStateTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// A sit of `seconds`, kept (a ring) unless it's shorter than `Sit.minimumSeconds`.
    func sit(_ date: Date, seconds: Double = 600, mode: SessionMode = .natural) -> Sit {
        let sit = Sit(startedAt: date, plannedSeconds: 600, mode: mode, timing: nil)
        sit.sitSeconds = seconds
        return sit
    }

    func home(_ sits: [Sit], now: Date) -> HomeState {
        HomeState(sits: sits, now: now, calendar: calendar)
    }

    // MARK: The last sit and the welcome

    @Test func theLastSitIsTheLatestToGrowARing() {
        let kept = sit(date(2026, 3, 1))
        let state = home([kept, sit(date(2026, 3, 2), seconds: 5)], now: date(2026, 3, 2, hour: 12))
        #expect(state.lastSit === kept)
        #expect(state.kept.count == 1)
        #expect(home([], now: .now).lastSit == nil)
    }

    @Test func welcomesAReturnAfterSeveralDaysAway() {
        let away = home([sit(date(2026, 3, 1))], now: date(2026, 3, 4))
        #expect(away.welcome != nil)
        #expect(Welcome.lines.contains(away.welcome ?? ""))
        #expect(home([sit(date(2026, 3, 3))], now: date(2026, 3, 4)).welcome == nil)
        #expect(home([], now: date(2026, 3, 4)).welcome == nil)
    }

    @Test func anAccidentalStartDoesntEndTheWelcome() {
        // A few seconds yesterday grew no ring, so the last sit kept is still three days back.
        let state = home([sit(date(2026, 3, 1)), sit(date(2026, 3, 3), seconds: 8)], now: date(2026, 3, 4))
        #expect(state.welcome != nil)
    }

    // MARK: The starting plan

    @Test func noPlanDayWithoutAPlanUnderWay() {
        #expect(home([sit(date(2026, 3, 1))], now: date(2026, 3, 2)).planToday == nil)
    }

    @Test func todaysPlanDayCountsTheDaysSatSinceItStarted() {
        var state = home([sit(date(2026, 2, 27)), sit(date(2026, 3, 1)), sit(date(2026, 3, 2), seconds: 5),
                          sit(date(2026, 3, 3))],
                         now: date(2026, 3, 3, hour: 20))
        state.planStarted = date(2026, 3, 1, hour: 8).timeIntervalSince1970
        // The 1st counts, the sit before the plan doesn't, nor the accidental start; today is sat.
        #expect(state.planToday == .step(StartingPlan.step(2), done: true))
    }

    // MARK: Undo

    @Test func undoIsOfferedOnlyWithNothingOpenOverTheTrees() {
        var state = home([sit(date(2026, 3, 1))], now: date(2026, 3, 1, hour: 12))
        #expect(state.offersUndo)
        for cover in HomeState.Cover.allCases {
            state.covers = [cover]
            #expect(!state.offersUndo, "\(cover)")
        }
    }

    // MARK: The hint

    @Test func tellsTheFirstHintTheSitsHaveEarned() {
        let now = date(2026, 3, 10)
        #expect(home([sit(date(2026, 3, 1))], now: now).hint == nil)
        let two = home([sit(date(2026, 3, 1)), sit(date(2026, 3, 2))], now: now)
        #expect(two.hint == .tapRing)
        // An accidental start isn't a sit kept.
        #expect(home([sit(date(2026, 3, 1)), sit(date(2026, 3, 2), seconds: 5)], now: now).hint == nil)
    }

    @Test func noHintWhileSomethingIsOpenOrOnADayOneWasTold() {
        let sits = (1...5).map { sit(date(2026, 3, $0)) }
        var state = home(sits, now: date(2026, 3, 10, hour: 18))
        state.hintsSeen = TreeHint.encode([.tapRing])
        #expect(state.hint == .replay)
        state.covers = [.stats]
        #expect(state.hint == nil)
        state.covers = []
        state.hintShownAt = date(2026, 3, 10, hour: 8).timeIntervalSince1970
        #expect(state.hint == nil)
        state.hintShownAt = date(2026, 3, 9).timeIntervalSince1970
        #expect(state.hint == .replay)
    }

    @Test func reduceMotionSkipsTheReplayHint() {
        var state = home((1...10).map { sit(date(2026, 3, $0)) }, now: date(2026, 3, 20))
        state.hintsSeen = TreeHint.encode([.tapRing])
        state.reduceMotion = true
        #expect(state.hint == .explore)
    }

    // MARK: The year

    @Test func offersTheYearJustOverOnce() {
        var state = home([sit(date(2025, 3, 1)), sit(date(2025, 9, 1)), sit(date(2026, 2, 20))], now: date(2026, 3, 5))
        #expect(state.yearToOffer()?.number == 1)
        #expect(state.yearToOffer()?.sits == 3)
        state.yearsCelebrated = 1
        #expect(state.yearToOffer() == nil)
    }

    @Test func letsAYearGoOnceItsMonthIsOver() {
        let state = home([sit(date(2025, 3, 1))], now: date(2026, 4, 15))
        #expect(state.yearToOffer() == nil)
        // The Debug hook tells a year whatever the calendar says.
        #expect(state.yearToOffer(forced: 1)?.number == 1)
        #expect(home([], now: date(2026, 3, 5)).yearToOffer(forced: 1) == nil)
    }

    @Test func noYearBeforeTheFirstAnniversary() {
        #expect(home([sit(date(2025, 6, 1))], now: date(2026, 3, 5)).yearToOffer() == nil)
    }

    // MARK: The line under the tree

    @Test func theTreeLineGoesHighlightWelcomeSettledHintThenTotals() {
        let total = RingStats(sits: 12, minutes: 120, returns: 30)
        let box = RingStats(group: "4-4-4-4", sits: 3, minutes: 30, returns: 5)
        let highlighted = HomeState.treeLine(highlight: (label: "Square", stats: box), welcome: "Welcome.",
                                             settled: "March settled.", hint: .replay, total: total, mode: .box)
        #expect(highlighted == .highlight("Square · \(HomeState.describe(box))"))
        #expect(HomeState.treeLine(highlight: nil, welcome: "Welcome.", settled: "March settled.", hint: .replay,
                                   total: total, mode: nil) == .welcome("Welcome."))
        #expect(HomeState.treeLine(highlight: nil, welcome: nil, settled: "March settled.", hint: .replay,
                                   total: total, mode: nil) == .settled("March settled."))
        #expect(HomeState.treeLine(highlight: nil, welcome: nil, settled: nil, hint: .replay,
                                   total: total, mode: nil) == .hint(.replay))
        #expect(HomeState.treeLine(highlight: nil, welcome: nil, settled: nil, hint: nil,
                                   total: total, mode: nil) == .totals(HomeState.describe(total)))
    }

    @Test func theTotalsCountSitsAndReturnsThenTheTime() {
        let text = HomeState.describe(RingStats(sits: 12, minutes: 120, returns: 30))
        let lines = text.split(separator: "\n")
        #expect(lines.count == 2)
        #expect(lines.first == "12 sits · 30 returns")
    }

    @Test func anEmptyTreeSaysWhereItsFirstRingWillGrow() {
        #expect(HomeState.totals(RingStats(), mode: nil) == "Your first ring will grow here.")
        #expect(HomeState.totals(RingStats(), mode: .bodyScan)
            == "Your first \(SessionMode.bodyScan.titleInSentence) ring will grow here.")
    }
}
