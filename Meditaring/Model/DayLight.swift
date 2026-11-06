import Foundation

/// Where the day's light is: roughly when the sun is up where the phone is, from the season alone
/// (no location is asked for), and where in the sky it comes from. The summary dims to lamplight
/// after dark, and the light on the wood follows the sun across the day.
enum DayLight {
    /// Now, or in Debug builds the hour set by MEDITARING_DEBUG_HOUR=22.5, to see night and day on
    /// demand.
    static var now: Date {
        #if DEBUG
        if let hour = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_HOUR"].flatMap(Double.init) {
            return Calendar.current.startOfDay(for: .now).addingTimeInterval(hour * 3600)
        }
        #endif
        return .now
    }

    /// Hours, local time, the sun is up: about 6:30 to 18:30 at the equinoxes, with longer days
    /// towards midsummer and shorter towards midwinter, as at mid-latitudes.
    static func daylight(on date: Date, southern: Bool = Season.isSouthern(),
                         calendar: Calendar = .current) -> (rise: Double, set: Double) {
        let warmth = Season.warmth(of: date, southern: southern, calendar: calendar)
        return (rise: 6.5 - 1.25 * warmth, set: 18.5 + 2.25 * warmth)
    }

    /// The hour of the day, with minutes as a fraction.
    static func hour(of date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
    }

    /// Whether it's dark out: from a little after sunset to a little before sunrise.
    static func isNight(_ date: Date = DayLight.now, southern: Bool = Season.isSouthern(),
                        calendar: Calendar = .current) -> Bool {
        let day = daylight(on: date, southern: southern, calendar: calendar)
        let hour = hour(of: date, calendar: calendar)
        return hour < day.rise - 0.5 || hour >= day.set + 0.5
    }

    /// Where the light falls from on a slice lying on the page, as a fraction of its width and
    /// height from the top left, and how warm it is (0 white noon light, 1 low amber sun).
    /// Low from the left (east) in the morning, high at noon, low from the right (west) towards
    /// evening; after dark, a lamp above and to the left, as the light has always sat.
    static func source(at date: Date = DayLight.now, southern: Bool = Season.isSouthern(),
                       calendar: Calendar = .current) -> (x: Double, y: Double, warmth: Double) {
        let day = daylight(on: date, southern: southern, calendar: calendar)
        let hour = hour(of: date, calendar: calendar)
        guard hour >= day.rise, hour <= day.set else { return (0.34, 0.28, 0.55) }
        let through = (hour - day.rise) / (day.set - day.rise)
        // Height of the sun: 0 on the horizon, 1 at noon.
        let height = sin(through * .pi)
        return (x: 0.12 + 0.76 * through, y: 0.42 - 0.24 * height, warmth: max(0, 1 - 1.6 * height))
    }

    /// The part of the day a sit began in, as a ring is named for it.
    static func partOfDay(_ date: Date, calendar: Calendar = .current) -> String {
        switch hour(of: date, calendar: calendar) {
        case ..<5: "night"
        case ..<12: "morning"
        case ..<17: "afternoon"
        case ..<21: "evening"
        default: "night"
        }
    }

    /// "A November evening ring": the month and the part of the day the sit began in.
    static func ringName(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let month = date.formatted(Date.FormatStyle(locale: locale, calendar: calendar).month(.wide))
        let article = month.first.map { "AEIOU".contains($0.uppercased()) } == true ? "An" : "A"
        return "\(article) \(month) \(partOfDay(date, calendar: calendar)) ring"
    }
}
