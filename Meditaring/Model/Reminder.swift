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
        case .none: String(localized: "Nothing", comment: "Settings, Reminder, 'Linked to' picker: no everyday moment")
        case .wakingUp: String(localized: "Waking up", comment: "Settings, Reminder, 'Linked to' picker")
        case .coffee: String(localized: "Morning coffee", comment: "Settings, Reminder, 'Linked to' picker")
        case .lunch: String(localized: "Lunch", comment: "Settings, Reminder, 'Linked to' picker")
        case .gettingHome: String(localized: "Getting home", comment: "Settings, Reminder, 'Linked to' picker")
        case .bed: String(localized: "Going to bed", comment: "Settings, Reminder, 'Linked to' picker")
        case .custom: String(localized: "Something else…", comment: "Settings, Reminder, 'Linked to' picker: the meditator writes their own routine")
        }
    }

    /// How a reminder opens with it, ready to go before a comma. Nil for no routine, and for one
    /// of the meditator's own, whose words come from `DailyReminder.customRoutine`.
    var cue: String? {
        switch self {
        case .none, .custom: nil
        case .wakingUp: String(localized: "As your day begins", comment: "Reminder notification: opens the line for a reminder linked to waking up, before a comma")
        case .coffee: String(localized: "With your coffee done", comment: "Reminder notification: opens the line for a reminder linked to morning coffee, before a comma")
        case .lunch: String(localized: "After lunch", comment: "Reminder notification: opens the line for a reminder linked to lunch, before a comma")
        case .gettingHome: String(localized: "Now that you're home", comment: "Reminder notification: opens the line for a reminder linked to getting home, before a comma")
        case .bed: String(localized: "Before bed", comment: "Reminder notification: opens the line for a reminder linked to going to bed, before a comma")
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

/// Which days the reminder comes on and when: the same time every day, or each day of the week
/// on or off with a time of its own. The per-day choices are kept while every day is in use, so
/// switching back finds them as they were left.
/// Persisted as "1|1:480,0:480,…" — whether each day has its own, then Sunday through Saturday.
struct ReminderWeek: Sendable, Equatable, RawRepresentable {
    static let storageKey = "reminder.week"

    struct Day: Sendable, Equatable {
        var isOn = true
        /// Minutes after midnight.
        var minutes: Int
    }

    /// Off: every day comes at `DailyReminder.minutes`. On: each day follows `days`.
    var perDay = false
    /// Sunday through Saturday, the order of `Calendar`'s weekdays 1...7.
    private(set) var days: [Day]

    init(minutes: Int = DailyReminder.defaultMinutes) {
        days = Array(repeating: Day(minutes: minutes), count: 7)
    }

    /// Anything that isn't a flag and seven days in range falls back to every day.
    init?(rawValue: String) {
        let parts = rawValue.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 2, let flag = Int(parts[0]), flag == 0 || flag == 1 else { return nil }
        let days = parts[1].split(separator: ",").compactMap { entry -> Day? in
            let fields = entry.split(separator: ":")
            guard fields.count == 2, let on = Int(fields[0]), on == 0 || on == 1,
                  let minutes = Int(fields[1]), (0..<24 * 60).contains(minutes) else { return nil }
            return Day(isOn: on == 1, minutes: minutes)
        }
        guard days.count == 7 else { return nil }
        perDay = flag == 1
        self.days = days
    }

    var rawValue: String {
        "\(perDay ? 1 : 0)|" + days.map { "\($0.isOn ? 1 : 0):\($0.minutes)" }.joined(separator: ",")
    }

    /// A day by `Calendar` weekday, 1 for Sunday through 7 for Saturday.
    subscript(weekday: Int) -> Day {
        get { days[(weekday - 1) % 7] }
        set { days[(weekday - 1) % 7] = Day(isOn: newValue.isOn, minutes: min(max(newValue.minutes, 0), 24 * 60 - 1)) }
    }

    /// When the reminder comes on `weekday`, or nil on a day left out.
    func minutes(onWeekday weekday: Int, everyDay: Int) -> Int? {
        guard perDay else { return everyDay }
        let day = self[weekday]
        return day.isOn ? day.minutes : nil
    }

    /// Whether any day still has a reminder.
    var anyDayOn: Bool { !perDay || days.contains(where: \.isOn) }

    /// Every day set to the same time, as when a routine is linked.
    mutating func setAll(minutes: Int) {
        for weekday in 1...7 { self[weekday].minutes = minutes }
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
    /// Which days it comes on. Every day at `minutes` unless set day by day.
    var week = ReminderWeek()

    /// How the reminder opens, ready to go before a comma, or nil when it names no routine.
    var cue: String? {
        guard anchor == .custom else { return anchor.cue }
        return Self.cue(fromRoutine: customRoutine)
    }

    /// The meditator's words, tidied to open a sentence: trimmed, without closing punctuation,
    /// and with a capital first letter, as the meditator's language writes it. The rest is kept as
    /// typed, so names keep their capitals.
    static func cue(fromRoutine routine: String) -> String? {
        var words = routine.trimmingCharacters(in: .whitespacesAndNewlines)
        while let last = words.last, last.isPunctuation || last.isWhitespace { words.removeLast() }
        words = String(words.prefix(customRoutineLimit)).trimmingCharacters(in: .whitespaces)
        return words.isEmpty ? nil : words.capitalizedFirst
    }

    static var title: String { String(localized: "A moment to sit", comment: "Reminder notification title") }

    /// One of a few gentle lines, chosen by `day` so the wording changes from one day to the next.
    func body(day: Int) -> String {
        let lines: [String]
        if let cue {
            lines = [
                String(localized: "\(cue), a few quiet minutes are here if you'd like them.", comment: "Reminder notification text, linked to a routine; the routine's words open it, as they begin a sentence ('After lunch', or the meditator's own)"),
                String(localized: "\(cue), maybe a short sit? Even a few breaths count.", comment: "Reminder notification text, linked to a routine; the routine's words open it, as they begin a sentence ('After lunch', or the meditator's own)"),
                String(localized: "\(cue), your tree is here whenever you're ready.", comment: "Reminder notification text, linked to a routine; the routine's words open it, as they begin a sentence ('After lunch', or the meditator's own)"),
            ]
        } else {
            lines = [
                String(localized: "A few quiet minutes are here, whenever you're ready.", comment: "Reminder notification text, when not linked to a routine"),
                String(localized: "If today has room for a sit, your tree is here.", comment: "Reminder notification text, when not linked to a routine"),
                String(localized: "One slow breath out. A sit is here if you'd like one.", comment: "Reminder notification text, when not linked to a routine"),
                String(localized: "Even a few minutes is a sit. Begin whenever suits you.", comment: "Reminder notification text, when not linked to a routine"),
            ]
        }
        let index = ((day % lines.count) + lines.count) % lines.count
        return lines[index]
    }

    /// The wording for the reminder at `date`. Each date keeps its line however often it's rescheduled.
    /// One that comes several days after the last sit greets the return as a fresh start instead.
    func body(on date: Date, lastSitAt: Date? = nil, calendar: Calendar = .current) -> String {
        if Welcome.isReturn(lastSitAt: lastSitAt, now: date, calendar: calendar) {
            return Welcome.pick(returnLines, on: date)
        }
        return body(day: Int((date.timeIntervalSince1970 / 86_400).rounded(.down)))
    }

    /// The lines for a reminder after several days away: a fresh start, with no count of the days.
    var returnLines: [String] {
        if let cue {
            [
                String(localized: "\(cue), a new ring starts today.", comment: "Reminder notification text after several days without a sit, linked to a routine; the routine's words open it, as they begin a sentence ('After lunch', or the meditator's own)"),
                String(localized: "\(cue), today is a fresh start. Your tree is here.", comment: "Reminder notification text after several days without a sit, linked to a routine; the routine's words open it, as they begin a sentence ('After lunch', or the meditator's own)"),
            ]
        } else {
            [
                String(localized: "A new ring starts today, whenever you're ready.", comment: "Reminder notification text after several days without a sit, when not linked to a routine"),
                String(localized: "Today is a fresh start. Your tree is here.", comment: "Home greeting, and reminder text, after several days without a sit"),
            ]
        }
    }

    /// What the next reminder will say, to show beside its settings.
    func nextBody(from now: Date = .now, lastSitAt: Date?, calendar: Calendar = .current) -> String {
        let next = upcoming(from: now, lastSitAt: lastSitAt, calendar: calendar, days: 8).first ?? now
        return body(on: next, lastSitAt: lastSitAt, calendar: calendar)
    }

    /// The moments the next reminders fall on, from `now`: at most one a day, at that day's time,
    /// leaving out days not chosen, any already past, and today's when a sit was kept today.
    func upcoming(from now: Date, lastSitAt: Date?, calendar: Calendar = .current,
                  days: Int = DailyReminder.daysAhead) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let satToday = lastSitAt.map { calendar.isDate($0, inSameDayAs: now) } ?? false
        return (0...days).compactMap { offset -> Date? in
            if offset == 0, satToday { return nil }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let minutes = week.minutes(onWeekday: calendar.component(.weekday, from: day), everyDay: minutes),
                  let at = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                  at > now
            else { return nil }
            return at
        }
        .prefix(days)
        .map { $0 }
    }

    /// The time as a date today, for a time picker.
    func time(on day: Date = .now, calendar: Calendar = .current) -> Date {
        Self.time(minutes, on: day, calendar: calendar)
    }

    /// `minutes` after midnight as a date on `day`, for a time picker.
    static func time(_ minutes: Int, on day: Date = .now, calendar: Calendar = .current) -> Date {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
    }

    static func minutes(of date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
