import Foundation
import Testing
@testable import Meditaring

struct ReminderTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }

    @Test func comesOnceADayAtItsTime() {
        let reminder = DailyReminder(minutes: 7 * 60 + 30)
        let upcoming = reminder.upcoming(from: date(10, 6), lastSitAt: nil, calendar: calendar, days: 3)
        #expect(upcoming == [date(10, 7, 30), date(11, 7, 30), date(12, 7, 30)])
    }

    @Test func todaysIsLeftOutOnceItsTimeHasPassed() {
        let reminder = DailyReminder(minutes: 7 * 60)
        let upcoming = reminder.upcoming(from: date(10, 9), lastSitAt: nil, calendar: calendar, days: 2)
        #expect(upcoming == [date(11, 7), date(12, 7)])
    }

    @Test func staysQuietOnADayAlreadySat() {
        let reminder = DailyReminder(minutes: 21 * 60)
        let upcoming = reminder.upcoming(from: date(10, 9), lastSitAt: date(10, 8), calendar: calendar, days: 2)
        #expect(upcoming == [date(11, 21), date(12, 21)])
        // Yesterday's sit leaves today's reminder in place.
        let afterYesterday = reminder.upcoming(from: date(10, 9), lastSitAt: date(9, 22), calendar: calendar, days: 1)
        #expect(afterYesterday == [date(10, 21)])
    }

    @Test func keepsWithinTheNotificationLimit() {
        let upcoming = DailyReminder().upcoming(from: date(10, 6), lastSitAt: nil, calendar: calendar)
        #expect(upcoming.count == DailyReminder.daysAhead)
        #expect(DailyReminder.daysAhead <= 64)
    }

    /// The reminder invites; it never scolds or counts what was missed.
    @Test func neverMentionsStreaksOrMissedDays() {
        let banned = ["streak", "miss", "broke", "forget", "forgot", "behind", "don't", "lost", "again", "yet", "should"]
        for anchor in ReminderAnchor.allCases {
            let reminder = DailyReminder(anchor: anchor)
            for day in 0..<12 {
                let body = reminder.body(day: day).lowercased()
                for word in banned { #expect(!body.contains(word), "\(anchor): \(body)") }
            }
        }
        for word in banned { #expect(!DailyReminder.title.lowercased().contains(word)) }
    }

    @Test func aLinkedRoutineOpensTheReminder() {
        let reminder = DailyReminder(anchor: .coffee)
        for day in 0..<3 { #expect(reminder.body(day: day).hasPrefix("With your coffee done, ")) }
        let cues = ReminderAnchor.allCases.compactMap(\.cue)
        for day in 0..<4 {
            let body = DailyReminder().body(day: day)
            #expect(!cues.contains { body.hasPrefix($0) })
        }
    }

    @Test func aRoutineOfYourOwnOpensTheReminder() {
        let reminder = DailyReminder(anchor: .custom, customRoutine: "  after I walk Rex. ")
        #expect(reminder.cue == "After I walk Rex")
        #expect(reminder.body(day: 0) == "After I walk Rex, a few quiet minutes are here if you'd like them.")
        #expect(ReminderAnchor.custom.usualMinutes == nil)
    }

    @Test func anUnwrittenRoutineReadsAsLinkedToNothing() {
        for routine in ["", "   ", "…!"] {
            let reminder = DailyReminder(anchor: .custom, customRoutine: routine)
            #expect(reminder.cue == nil)
            #expect(reminder.body(day: 2) == DailyReminder().body(day: 2))
        }
    }

    @Test func aLongRoutineIsCutToFit() {
        let cue = DailyReminder.cue(fromRoutine: String(repeating: "a", count: 200))
        #expect(cue?.count == DailyReminder.customRoutineLimit)
    }

    @Test func wordingChangesFromDayToDay() {
        let reminder = DailyReminder()
        #expect(reminder.body(day: 0) != reminder.body(day: 1))
        #expect(reminder.body(day: -1) == reminder.body(day: 3))
    }

    @Test func eachRoutineHasAUsualTime() {
        for anchor in ReminderAnchor.allCases where anchor != .none && anchor != .custom {
            let minutes = try! #require(anchor.usualMinutes)
            #expect((0..<24 * 60).contains(minutes))
        }
        #expect(ReminderAnchor.none.usualMinutes == nil)
    }

    @Test func timeRoundTripsThroughAPicker() {
        let reminder = DailyReminder(minutes: 21 * 60 + 45)
        #expect(DailyReminder.minutes(of: reminder.time(on: date(10, 0), calendar: calendar), calendar: calendar) == 21 * 60 + 45)
    }

    /// 10 March 2026 is a Tuesday, weekday 3.
    @Test func eachDayCanHaveItsOwnTimeOrBeLeftOut() {
        var week = ReminderWeek(minutes: 7 * 60)
        week.perDay = true
        week[4].isOn = false              // Wednesday left out
        week[5].minutes = 20 * 60         // Thursday in the evening
        let reminder = DailyReminder(minutes: 9 * 60, week: week)
        let upcoming = reminder.upcoming(from: date(10, 6), lastSitAt: nil, calendar: calendar, days: 3)
        #expect(upcoming == [date(10, 7), date(12, 20), date(13, 7)])
    }

    @Test func everyDayIgnoresTheDaysSetOneByOne() {
        var week = ReminderWeek(minutes: 7 * 60)
        week[4].isOn = false
        let reminder = DailyReminder(minutes: 9 * 60, week: week)
        let upcoming = reminder.upcoming(from: date(10, 6), lastSitAt: nil, calendar: calendar, days: 3)
        #expect(upcoming == [date(10, 9), date(11, 9), date(12, 9)])
    }

    @Test func noDayChosenMeansNoReminder() {
        var week = ReminderWeek()
        week.perDay = true
        for weekday in 1...7 { week[weekday].isOn = false }
        #expect(!week.anyDayOn)
        #expect(DailyReminder(week: week).upcoming(from: date(10, 6), lastSitAt: nil, calendar: calendar).isEmpty)
    }

    @Test func aSkippedDayIsStillFollowedByTheNextOnesWording() {
        var week = ReminderWeek()
        week.perDay = true
        week[3].isOn = false
        week[4].isOn = false
        let reminder = DailyReminder(week: week)
        #expect(reminder.nextBody(from: date(10, 6), lastSitAt: nil) == reminder.body(on: date(12, 8)))
    }

    @Test func theWeekRoundTripsAndRejectsNonsense() {
        var week = ReminderWeek(minutes: 6 * 60 + 15)
        week.perDay = true
        week[1].isOn = false
        week[7].minutes = 22 * 60
        #expect(ReminderWeek(rawValue: week.rawValue) == week)
        #expect(ReminderWeek(rawValue: "") == nil)
        #expect(ReminderWeek(rawValue: "1|1:480,1:480") == nil)
        #expect(ReminderWeek(rawValue: "1|" + Array(repeating: "1:1440", count: 7).joined(separator: ",")) == nil)
        #expect(ReminderWeek(rawValue: "2|" + Array(repeating: "1:480", count: 7).joined(separator: ",")) == nil)
    }
}
