import Foundation
import Testing
@testable import Meditaring

struct StartingPlanTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }

    func today(_ sits: [Date], now: Date, startedAt: Date? = nil) -> StartingPlan.Today {
        StartingPlan.today(sitDates: sits, startedAt: startedAt ?? date(1, 8), now: now, calendar: calendar)
    }

    @Test func beginsOnDayOneWithFiveMinutesOfNaturalBreath() {
        #expect(today([], now: date(1, 9)) == .step(StartingPlan.step(1), done: false))
        let first = StartingPlan.step(1)
        #expect(first.mode == .natural)
        #expect(first.minutes == 5)
        #expect(first.title == "First week · day 1 of 7")
    }

    @Test func aSitTodayDoesTheDay() {
        #expect(today([date(1, 9)], now: date(1, 21)) == .step(StartingPlan.step(1), done: true))
        // The next day moves on.
        #expect(today([date(1, 9)], now: date(2, 7)) == .step(StartingPlan.step(2), done: false))
    }

    /// Days off leave the plan where it was: it waits for the next day sat.
    @Test func movesOnByDaysSatNotTheCalendar() {
        #expect(today([date(1, 9)], now: date(9, 7)) == .step(StartingPlan.step(2), done: false))
        #expect(today([date(1, 9), date(9, 8)], now: date(9, 20)) == .step(StartingPlan.step(2), done: true))
    }

    @Test func moreSitsInADayCountOnce() {
        let sits = [date(1, 9), date(1, 12), date(1, 22)]
        #expect(today(sits, now: date(2, 7)) == .step(StartingPlan.step(2), done: false))
    }

    @Test func sitsBeforeThePlanDontCount() {
        let sits = [date(1, 7), date(2, 9)]
        #expect(today(sits, now: date(3, 7), startedAt: date(1, 8)) == .step(StartingPlan.step(2), done: false))
    }

    @Test func eachWeekIsALittleLonger() {
        #expect((1...7).allSatisfy { StartingPlan.step($0).minutes == 5 })
        #expect(StartingPlan.step(8).minutes == 7)
        #expect(StartingPlan.step(15).minutes == 10)
        #expect(StartingPlan.step(28).minutes == 12)
        #expect(StartingPlan.step(8).title == "Week 2 · day 1 of 7")
        #expect(StartingPlan.step(8).mode == nil)
        #expect(StartingPlan.totalDays == 28)
    }

    /// Each practice of the first week is one a beginner can follow; box breathing's holds wait.
    @Test func theFirstWeekTriesEachKindOfPractice() {
        let modes = (1...7).compactMap { StartingPlan.step($0).mode }
        #expect(Set(modes) == [.natural, .cyclicSigh, .bodyScan, .lovingKindness])
        #expect(StartingPlan.step(7).mode == nil)
    }

    @Test func endsAfterEveryDayIsSat() {
        let sits = (1...28).map { date($0, 9) }
        #expect(today(sits, now: date(28, 21)) == .step(StartingPlan.step(28), done: true))
        #expect(today(sits, now: date(29, 7)) == .complete)
    }

    @Test func aPracticeTurnedOffIsLeftToChoice() {
        var practices = PracticeSet()
        practices.set(.cyclicSigh, enabled: false)
        #expect(StartingPlan.step(3).mode(among: practices) == nil)
        #expect(StartingPlan.step(4).mode(among: practices) == .bodyScan)
    }

    @Test func noPlanUntilOneStarts() {
        #expect(StartingPlan.startDate(0) == nil)
        #expect(StartingPlan.startDate(1_000) == Date(timeIntervalSince1970: 1_000))
    }

    /// Like the welcome back, the plan's words invite and never scold.
    @Test func neverScolds() {
        let banned = ["streak", "miss", "behind", "should", "must", "fail", "forgot", "don't forget"]
        for number in 1...StartingPlan.totalDays {
            let note = StartingPlan.step(number).note.lowercased()
            for word in banned { #expect(!note.contains(word), "\(number): \(note)") }
        }
    }
}
