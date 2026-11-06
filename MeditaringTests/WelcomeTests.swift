import Foundation
import Testing
@testable import Meditaring

struct WelcomeTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }

    /// Words that would count or scold what was missed.
    static let banned = ["streak", "miss", "broke", "forget", "forgot", "behind", "don't", "lost", "again",
                         "yet", "should", "days", "while", "since", "gap", "away", "long"]

    @Test func greetsAfterSeveralDaysAway() {
        // Last sat late on the 7th; the 10th is three calendar days on.
        #expect(Welcome.isReturn(lastSitAt: date(7, 23), now: date(10, 6), calendar: calendar))
        #expect(Welcome.line(lastSitAt: date(1, 8), now: date(10, 9), calendar: calendar) != nil)
    }

    @Test func staysQuietAfterAShortBreak() {
        #expect(!Welcome.isReturn(lastSitAt: date(10, 7), now: date(10, 21), calendar: calendar))
        #expect(!Welcome.isReturn(lastSitAt: date(9, 22), now: date(10, 6), calendar: calendar))
        #expect(!Welcome.isReturn(lastSitAt: date(8, 6), now: date(10, 23), calendar: calendar))
    }

    @Test func aFirstSitIsNoReturn() {
        #expect(Welcome.line(lastSitAt: nil, now: date(10, 9), calendar: calendar) == nil)
    }

    @Test func opensWarmlyAndNeverCountsTheDays() {
        for line in Welcome.lines {
            let lower = line.lowercased()
            for word in Self.banned { #expect(!lower.contains(word), "\(line)") }
            #expect(line.allSatisfy { !$0.isNumber }, "\(line)")
        }
        #expect(Welcome.lines.contains("A new ring starts today."))
    }

    @Test func keepsItsLineForTheDay() {
        let morning = Welcome.line(lastSitAt: date(1, 8), now: date(10, 7), calendar: calendar)
        let later = Welcome.line(lastSitAt: date(1, 8), now: date(10, 7, 30), calendar: calendar)
        #expect(morning == later)
    }

    @Test func aReminderAfterAWhileGreetsAFreshStart() {
        for anchor in ReminderAnchor.allCases {
            let reminder = DailyReminder(anchor: anchor)
            let body = reminder.body(on: date(10, 8), lastSitAt: date(5, 8), calendar: calendar)
            #expect(reminder.returnLines.contains(body))
            for line in reminder.returnLines {
                let lower = line.lowercased()
                for word in Self.banned { #expect(!lower.contains(word), "\(anchor): \(line)") }
            }
        }
        #expect(DailyReminder(anchor: .coffee).returnLines.allSatisfy { $0.hasPrefix("With your coffee done, ") })
    }

    @Test func aReminderSoonAfterASitKeepsItsUsualWording() {
        let reminder = DailyReminder()
        #expect(reminder.body(on: date(10, 8), lastSitAt: date(9, 8), calendar: calendar)
            == reminder.body(on: date(10, 8)))
    }

    /// Scheduled weeks ahead, the reminders turn to the fresh-start wording only once the days add up.
    @Test func laterRemindersTurnToAFreshStart() {
        let reminder = DailyReminder(minutes: 8 * 60)
        let upcoming = reminder.upcoming(from: date(10, 9), lastSitAt: date(10, 7), calendar: calendar, days: 4)
        let bodies = upcoming.map { reminder.body(on: $0, lastSitAt: date(10, 7), calendar: calendar) }
        #expect(!reminder.returnLines.contains(bodies[0]))   // the 11th
        #expect(!reminder.returnLines.contains(bodies[1]))   // the 12th
        #expect(reminder.returnLines.contains(bodies[2]))    // the 13th
    }
}
