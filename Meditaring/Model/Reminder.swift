import Foundation

/// An everyday moment a sit can follow. Tying a new habit to one you already have ("after my
/// coffee, I sit") makes it stick better than a bare alarm, so the reminder can name it.
enum ReminderAnchor: String, CaseIterable, Identifiable, Sendable {
    case none
    case wakingUp
    case coffee
    case lunch
    case gettingHome
    case bed
    /// A routine the meditator writes themselves.
    case custom

    var id: String { rawValue }

    /// How the picker names it.
    var title: String {
        switch self {
        case .none: "Nothing"
        case .wakingUp: "Waking up"
        case .coffee: "Morning coffee"
        case .lunch: "Lunch"
        case .gettingHome: "Getting home"
        case .bed: "Going to bed"
        case .custom: "Something else…"
        }
    }

    /// How a reminder opens with it, ready to go before a comma. Nil for no routine, and for one
    /// of the meditator's own, whose words come from `DailyReminder.customRoutine`.
    var cue: String? {
        switch self {
        case .none, .custom: nil
        case .wakingUp: "As your day begins"
        case .coffee: "With your coffee done"
        case .lunch: "After lunch"
        case .gettingHome: "Now that you're home"
        case .bed: "Before bed"
        }
    }

    /// When it usually happens, in minutes after midnight. Choosing it moves the reminder there.
    var usualMinutes: Int? {
        switch self {
        case .none, .custom: nil
        case .wakingUp: 7 * 60
        case .coffee: 7 * 60 + 30
        case .lunch: 13 * 60
        case .gettingHome: 18 * 60
        case .bed: 21 * 60 + 30
        }
    }
}

/// The optional daily reminder: when it comes, what it says, and which days it comes on.
///
/// It is worded to invite, never to scold: nothing about streaks, missed days or falling behind.
/// It also stays quiet on a day already sat, so it never asks for what's already been done.
struct DailyReminder: Equatable, Sendable {
    /// `@AppStorage` keys. Off until turned on.
    static let enabledKey = "reminder.on"
    static let minutesKey = "reminder.minutes"
    static let anchorKey = "reminder.anchor"
    static let customRoutineKey = "reminder.customRoutine"
    /// Long enough for "when the kids are finally asleep", short enough to fit a notification.
    static let customRoutineLimit = 60

    static let defaultMinutes = 8 * 60
    /// Reminders are scheduled one day at a time, so a day already sat can be skipped. This many
    /// are kept ahead, under iOS's limit of 64 pending notifications; opening the app tops them up.
    static let daysAhead = 60

    /// Minutes after midnight.
    var minutes: Int = DailyReminder.defaultMinutes
    var anchor: ReminderAnchor = .none
    /// The meditator's own routine, as it would open a sentence ("after I walk the dog"). Used
    /// only when `anchor` is `.custom`; left empty, the reminder reads as if linked to nothing.
    var customRoutine: String = ""

    /// How the reminder opens, ready to go before a comma, or nil when it names no routine.
    var cue: String? {
        guard anchor == .custom else { return anchor.cue }
        return Self.cue(fromRoutine: customRoutine)
    }

    /// The meditator's words, tidied to open a sentence: trimmed, without closing punctuation,
    /// and with a capital first letter. The rest is kept as typed, so names keep their capitals.
    static func cue(fromRoutine routine: String) -> String? {
        var words = routine.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = words.last, last.isPunctuation || last.isWhitespace { words.removeLast() }
        words = String(words.prefix(customRoutineLimit)).trimmingCharacters(in: .whitespaces)
        guard let first = words.first else { return nil }
        return first.uppercased() + words.dropFirst()
    }

    static let title = "A moment to sit"

    /// One of a few gentle lines, chosen by `day` so the wording changes from one day to the next.
    func body(day: Int) -> String {
        let lines: [String]
        if let cue {
            lines = [
                "\(cue), a few quiet minutes are here if you'd like them.",
                "\(cue), maybe a short sit? Even a few breaths count.",
                "\(cue), your tree is here whenever you're ready.",
            ]
        } else {
            lines = [
                "A few quiet minutes are here, whenever you're ready.",
                "If today has room for a sit, your tree is here.",
                "One slow breath out. A sit is here if you'd like one.",
                "Even a few minutes is a sit. Begin whenever suits you.",
            ]
        }
        let index = ((day % lines.count) + lines.count) % lines.count
        return lines[index]
    }

    /// The wording for the reminder at `date`. Each date keeps its line however often it's rescheduled.
    func body(on date: Date) -> String {
        body(day: Int((date.timeIntervalSince1970 / 86_400).rounded(.down)))
    }

    /// What the next reminder will say, to show beside its settings.
    func nextBody(from now: Date = .now, lastSitAt: Date?) -> String {
        body(on: upcoming(from: now, lastSitAt: lastSitAt, days: 2).first ?? now)
    }

    /// The moments the next reminders fall on, from `now`: one a day at `minutes`, leaving out
    /// any already past and today's when a sit was kept today.
    func upcoming(from now: Date, lastSitAt: Date?, calendar: Calendar = .current,
                  days: Int = DailyReminder.daysAhead) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let satToday = lastSitAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        let hour = minutes / 60, minute = minutes % 60
        return (0...days).compactMap { offset -> Date? in
            if offset == 0, satToday { return nil }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let at = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  at > now
            else { return nil }
            return at
        }
        .prefix(days)
        .map { $0 }
    }

    /// The time as a date today, for a time picker.
    func time(on day: Date = .now, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
    }

    static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
