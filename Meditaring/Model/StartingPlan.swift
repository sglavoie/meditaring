import Foundation

/// A gentle way in: four weeks of short daily sits. The first week is five minutes a day, each day
/// with a practice to try and one thing to notice; then each week is a little longer, with any
/// practice: seven minutes, then ten, then twelve.
///
/// It moves on by days sat, never by the calendar, so a day off doesn't leave anything behind:
/// the next day of the plan simply waits. Any sit that grows a ring counts for its day, whatever
/// its practice or length, and more sits in a day still count once.
enum StartingPlan {
    /// When the plan began, as seconds since 1970. 0 when no plan is under way.
    static let startedKey = "startingPlanStartedAt"
    /// Whether the introduction has been seen or skipped, so it opens on its own only once.
    static let introSeenKey = "introSeen"

    static let daysPerWeek = 7
    /// The first week's length, then each later week's.
    static let weekMinutes = [5, 7, 10, 12]
    static var totalDays: Int { weekMinutes.count * daysPerWeek }

    /// One day of the plan.
    struct Step: Equatable, Sendable {
        /// 1 through `totalDays`.
        let number: Int
        /// The practice to try, or nil to sit with any practice.
        let mode: SessionMode?
        let minutes: Int
        /// One thing to bring to the sit.
        let note: String

        var week: Int { (number - 1) / StartingPlan.daysPerWeek + 1 }
        var dayOfWeek: Int { (number - 1) % StartingPlan.daysPerWeek + 1 }

        /// "First week · day 3 of 7", "Week 2 · day 1 of 7".
        var title: String {
            let week = week == 1 ? "First week" : "Week \(week)"
            return "\(week) · day \(dayOfWeek) of \(StartingPlan.daysPerWeek)"
        }

        /// The practice this day uses, given which are on: a practice that's turned off is left
        /// to the meditator's choice instead.
        func mode(among practices: PracticeSet) -> SessionMode? {
            mode.flatMap { practices.isEnabled($0) ? $0 : nil }
        }
    }

    /// The first week: settling into the breath, then one practice of each kind to try, and a
    /// last day to sit with the one that suited best. Box breathing is left out: its holds are
    /// more to take on in a first week.
    static let firstWeek: [(mode: SessionMode?, note: String)] = [
        (.natural, "Feel the breath as it is. When you notice your mind has wandered, tap and come back. That's the whole practice."),
        (.natural, "Your mind will wander many times. Each tap is a moment of noticing, so every one is a success."),
        (.cyclicSigh, "Let the tones lead the breath: in through the nose, a little more in, then a long, slow breath out."),
        (.bodyScan, "Attention moves up through the body, from the feet. At each part, feel whatever is there, even if it's nothing much."),
        (.natural, "Try keeping your eyes closed the whole way through. The bell will tell you when the time is up."),
        (.lovingKindness, "Silently offer simple good wishes, starting with yourself. Warm feelings don't have to come."),
        (nil, "Choose the practice that suited you best this week."),
    ]

    static func step(_ number: Int) -> Step {
        let number = min(max(number, 1), totalDays)
        let week = (number - 1) / daysPerWeek
        let minutes = weekMinutes[week]
        if week == 0 {
            let day = firstWeek[number - 1]
            return Step(number: number, mode: day.mode, minutes: minutes, note: day.note)
        }
        let note = (number - 1) % daysPerWeek == 0
            ? "A little longer this week: \(minutes) minutes, with any practice you like."
            : "\(minutes) minutes, with any practice you like."
        return Step(number: number, mode: nil, minutes: minutes, note: note)
    }

    /// Where the plan stands today.
    enum Today: Equatable {
        /// Today's step, and whether a sit today has already done it.
        case step(Step, done: Bool)
        /// Every day of the plan has been sat.
        case complete
    }

    /// `sitDates` are the start times of the sits that grew a ring. Only sits from `startedAt`
    /// on count, one per calendar day.
    static func today(sitDates: [Date], startedAt: Date, now: Date = .now,
                      calendar: Calendar = .current) -> Today {
        let days = Set(sitDates.filter { $0 >= startedAt }.map { calendar.startOfDay(for: $0) })
        let today = calendar.startOfDay(for: now)
        let before = days.filter { $0 < today }.count
        if before >= totalDays { return .complete }
        return .step(step(before + 1), done: days.contains(today))
    }

    /// The start stored under `startedKey`, or nil when no plan is under way.
    static func startDate(_ stored: Double) -> Date? {
        stored > 0 ? Date(timeIntervalSince1970: stored) : nil
    }
}
