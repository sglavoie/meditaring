import Foundation

/// How numbers and amounts read across the app. Every amount is a whole sentence in the String
/// Catalog with its plural forms there, and numbers follow the meditator's locale ("1,757" in
/// English, "1 757" in French).
enum Format {
    static func number(_ n: Int) -> String {
        n.formatted(.number)
    }

    /// What a count counts. Each has its own plural entry in the catalog ("%lld sits"), since
    /// plurals can't be made by adding an ending. A string literal names one for short:
    /// `Format.count(n, "sit")`.
    enum Counted: String, CaseIterable, ExpressibleByStringLiteral {
        case sit
        case `return`
        case day
        case ring
        case breath
        case recentSit = "recent sit"
        case olderMonth = "older month"
        case earlierYear = "earlier year"
        case year
        case month
        case week
        case hour
        case minute

        init(stringLiteral value: String) {
            guard let counted = Counted(rawValue: value) else { preconditionFailure("Nothing counts \"\(value)\"") }
            self = counted
        }
    }

    /// "1 sit", "1,757 sits".
    static func count(_ n: Int, _ counted: Counted) -> String {
        switch counted {
        case .sit: String(localized: "\(n) sits", comment: "A count of sits: home, stats, the tree's poster and widgets, a ring's facts")
        case .return: String(localized: "\(n) returns", comment: "A count of returns to the breath: home, stats, a sit's summary and last sit, the intro")
        case .day: String(localized: "\(n) days", comment: "A count of days: a dormant line's length, days in a stats period, the longest streak, a year's days sat")
        case .ring: String(localized: "\(n) rings", comment: "A count of rings: Explore's caption, the tree's accessibility label")
        case .breath: String(localized: "\(n) breaths", comment: "A count of paced breaths in a sit's summary details")
        case .recentSit: String(localized: "\(n) recent sits", comment: "Tree accessibility label: the rings that are single recent sits, as in 'A tree of 3 recent sits, 2 older months'")
        case .olderMonth: String(localized: "\(n) older months", comment: "Tree accessibility label: the rings that each hold an older month")
        case .earlierYear: String(localized: "\(n) earlier years", comment: "Tree accessibility label: the rings that each hold an earlier year")
        case .year: String(localized: "\(n) years", comment: "Practice time, its years part: '2 years, 1 month, 1 hour'")
        case .month: String(localized: "\(n) months", comment: "Practice time, its months part (a month is 30 days, 10 hours)")
        case .week: String(localized: "\(n) weeks", comment: "Practice time, its weeks part: '1 week, 1 day'")
        case .hour: String(localized: "\(n) hours", comment: "Practice time, its hours part: '16 hours, 40 minutes'")
        case .minute: String(localized: "\(n) minutes", comment: "Practice time, its minutes part: '16 hours, 40 minutes'")
        }
    }

    /// Calendar-free units, so totals never depend on which months they fell in:
    /// a year is 365 days and a month a twelfth of that (30 days, 10 hours).
    private static let units: [(minutes: Int, counted: Counted)] = [
        (525_600, .year),
        (43_800, .month),
        (10_080, .week),
        (1_440, .day),
        (60, .hour),
        (1, .minute),
    ]

    /// Practice time from the largest unit down, skipping empty ones:
    /// 1,000 minutes is "16 hours, 40 minutes". The parts are listed as the locale lists them.
    static func practiceTime(minutes: Double) -> String {
        var left = Int(minutes.rounded())
        guard left > 0 else {
            return String(localized: "under a minute", comment: "Practice time of less than a minute, where a total such as '16 hours, 40 minutes' would go")
        }
        var parts: [String] = []
        for unit in units where left >= unit.minutes {
            parts.append(count(left / unit.minutes, unit.counted))
            left %= unit.minutes
        }
        return parts.formatted(.list(type: .and, width: .narrow))
    }

    /// A sit's interruptions in a line: "Paused once for 40 sec", "Paused 3 times for 12 minutes in all".
    /// Nil when it wasn't paused.
    static func pauses(_ pauses: [SitPause]) -> String? {
        guard !pauses.isEmpty else { return nil }
        let length = sitLength(seconds: pauses.reduce(0) { $0 + $1.seconds })
        return pauses.count == 1
            ? String(localized: "Paused once for \(length)", comment: "A sit's one pause, in its facts and on the last sit; the value is a length like '40 sec' or '2 minutes'")
            : String(localized: "Paused \(pauses.count) times for \(length) in all", comment: "A sit's pauses (always 2 or more), in its facts and on the last sit; the second value is their total length like '12 minutes'")
    }

    /// How long one sit lasted: seconds under a minute ("40 sec"), practice time above it.
    static func sitLength(seconds: Double) -> String {
        seconds < 60
            ? String(localized: "\(Int(seconds.rounded())) sec", comment: "A length under a minute, in seconds: a sit, a pause, time after the bell")
            : practiceTime(minutes: seconds / 60)
    }
}
