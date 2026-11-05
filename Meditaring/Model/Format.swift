import Foundation

/// How numbers read across the app. The text is English, so numbers follow English grouping
/// ("1,757") whatever the device region.
enum Format {
    private static let english = Locale(identifier: "en_US")

    static func number(_ n: Int) -> String {
        n.formatted(.number.locale(english))
    }

    /// "1 sit", "1,757 sits".
    static func count(_ n: Int, _ singular: String, _ plural: String? = nil) -> String {
        "\(number(n)) \(n == 1 ? singular : plural ?? singular + "s")"
    }

    /// Calendar-free units, so totals never depend on which months they fell in:
    /// a year is 365 days and a month a twelfth of that (30 days, 10 hours).
    private static let units: [(minutes: Int, name: String)] = [
        (525_600, "year"),
        (43_800, "month"),
        (10_080, "week"),
        (1_440, "day"),
        (60, "hour"),
        (1, "minute"),
    ]

    /// Practice time from the largest unit down, skipping empty ones:
    /// 1,000 minutes is "16 hours, 40 minutes".
    static func practiceTime(minutes: Double) -> String {
        var left = Int(minutes.rounded())
        guard left > 0 else { return "under a minute" }
        var parts: [String] = []
        for unit in units where left >= unit.minutes {
            parts.append(count(left / unit.minutes, unit.name))
            left %= unit.minutes
        }
        return parts.joined(separator: ", ")
    }

    /// A sit's interruptions in a line: "Paused once for 40 sec", "Paused 3 times for 12 minutes in all".
    /// Nil when it wasn't paused.
    static func pauses(_ pauses: [SitPause]) -> String? {
        guard !pauses.isEmpty else { return nil }
        let length = sitLength(seconds: pauses.reduce(0) { $0 + $1.seconds })
        return pauses.count == 1
            ? "Paused once for \(length)"
            : "Paused \(number(pauses.count)) times for \(length) in all"
    }

    /// How long one sit lasted: seconds under a minute ("40 sec"), practice time above it.
    static func sitLength(seconds: Double) -> String {
        seconds < 60 ? "\(Int(seconds.rounded())) sec" : practiceTime(minutes: seconds / 60)
    }
}
