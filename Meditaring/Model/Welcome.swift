import Foundation

/// What greets a meditator coming back after several days without a sit.
///
/// A return reads as a fresh start, never as a count of what was missed: people restart more
/// readily at moments that feel like a new beginning (Dai & Milkman's fresh-start effect).
/// So it names no number of days and says nothing about streaks or gaps.
enum Welcome {
    /// Three calendar days on from the last sit's day, so two whole days without one.
    static let daysAway = 3

    /// Whether `now` falls far enough after the last sit to greet a return. Never before a first sit,
    /// which the tree's own "your first ring" caption covers.
    static func isReturn(lastSitAt: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        guard let lastSitAt,
              let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastSitAt),
                                                 to: calendar.startOfDay(for: now)).day
        else { return false }
        return days >= daysAway
    }

    /// The home screen's line, or nil when there's no return to greet.
    static func line(lastSitAt: Date?, now: Date = .now, calendar: Calendar = .current) -> String? {
        guard isReturn(lastSitAt: lastSitAt, now: now, calendar: calendar) else { return nil }
        return pick(lines, on: now)
    }

    static let lines = [
        String(localized: "A new ring starts today.", comment: "Home, greeting after several days without a sit"),
        String(localized: "Welcome. A new ring starts today.", comment: "Home, greeting after several days without a sit"),
        String(localized: "Good to see you. Today is a fresh start.", comment: "Home, greeting after several days without a sit"),
        String(localized: "Today is a fresh start. Your tree is here.", comment: "Home greeting, and reminder text, after several days without a sit"),
    ]

    /// One of `lines`, chosen by the day so a return keeps its line for the whole day.
    static func pick(_ lines: [String], on date: Date) -> String {
        let day = Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
        return lines[((day % lines.count) + lines.count) % lines.count]
    }
}
