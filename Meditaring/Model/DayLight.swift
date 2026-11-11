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
        Part(hour: hour(of: date, calendar: calendar)).rawValue
    }

    /// The parts of the day: night until 5, morning until noon, afternoon until 5 pm, evening until 9.
    enum Part: String {
        case morning, afternoon, evening, night

        init(hour: Double) {
            self = switch hour {
            case ..<5: .night
            case ..<12: .morning
            case ..<17: .afternoon
            case ..<21: .evening
            default: .night
            }
        }
    }

    /// Calendars whose months are the Gregorian ones, January to December, whatever they count
    /// the years from.
    static let gregorianMonths: Set<Calendar.Identifier> = [.gregorian, .iso8601, .buddhist, .japanese, .republicOfChina]

    /// "A November evening ring": the month and the part of the day the sit began in. Each name is
    /// a whole entry in the catalog, as the article and the word order change with the month and
    /// the language: the catalog names a Gregorian month. Other calendars' months (Kislev, Jumada II)
    /// are named by `locale`, in a sentence that needs no article before them.
    static func ringName(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let part = Part(hour: hour(of: date, calendar: calendar))
        guard gregorianMonths.contains(calendar.identifier) else {
            let month = date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide))
            return switch part {
            case .morning: String(localized: "A morning ring in \(month)", comment: "A sit's summary title, in a calendar other than the Gregorian: a ring named for the part of the day (morning) and the month (e.g. Kislev, Jumada II) the sit began in")
            case .afternoon: String(localized: "An afternoon ring in \(month)", comment: "A sit's summary title, in a calendar other than the Gregorian: a ring named for the part of the day (afternoon) and the month (e.g. Kislev, Jumada II) the sit began in")
            case .evening: String(localized: "An evening ring in \(month)", comment: "A sit's summary title, in a calendar other than the Gregorian: a ring named for the part of the day (evening) and the month (e.g. Kislev, Jumada II) the sit began in")
            case .night: String(localized: "A night ring in \(month)", comment: "A sit's summary title, in a calendar other than the Gregorian: a ring named for the part of the day (night) and the month (e.g. Kislev, Jumada II) the sit began in")
            }
        }
        return switch (calendar.component(.month, from: date), part) {
        case (1, .morning): String(localized: "A January morning ring", comment: "A sit's summary title: a ring named for the month (January) and part of the day (morning) the sit began in")
        case (1, .afternoon): String(localized: "A January afternoon ring", comment: "A sit's summary title: a ring named for the month (January) and part of the day (afternoon) the sit began in")
        case (1, .evening): String(localized: "A January evening ring", comment: "A sit's summary title: a ring named for the month (January) and part of the day (evening) the sit began in")
        case (1, .night): String(localized: "A January night ring", comment: "A sit's summary title: a ring named for the month (January) and part of the day (night) the sit began in")
        case (2, .morning): String(localized: "A February morning ring", comment: "A sit's summary title: a ring named for the month (February) and part of the day (morning) the sit began in")
        case (2, .afternoon): String(localized: "A February afternoon ring", comment: "A sit's summary title: a ring named for the month (February) and part of the day (afternoon) the sit began in")
        case (2, .evening): String(localized: "A February evening ring", comment: "A sit's summary title: a ring named for the month (February) and part of the day (evening) the sit began in")
        case (2, .night): String(localized: "A February night ring", comment: "A sit's summary title: a ring named for the month (February) and part of the day (night) the sit began in")
        case (3, .morning): String(localized: "A March morning ring", comment: "A sit's summary title: a ring named for the month (March) and part of the day (morning) the sit began in")
        case (3, .afternoon): String(localized: "A March afternoon ring", comment: "A sit's summary title: a ring named for the month (March) and part of the day (afternoon) the sit began in")
        case (3, .evening): String(localized: "A March evening ring", comment: "A sit's summary title: a ring named for the month (March) and part of the day (evening) the sit began in")
        case (3, .night): String(localized: "A March night ring", comment: "A sit's summary title: a ring named for the month (March) and part of the day (night) the sit began in")
        case (4, .morning): String(localized: "An April morning ring", comment: "A sit's summary title: a ring named for the month (April) and part of the day (morning) the sit began in")
        case (4, .afternoon): String(localized: "An April afternoon ring", comment: "A sit's summary title: a ring named for the month (April) and part of the day (afternoon) the sit began in")
        case (4, .evening): String(localized: "An April evening ring", comment: "A sit's summary title: a ring named for the month (April) and part of the day (evening) the sit began in")
        case (4, .night): String(localized: "An April night ring", comment: "A sit's summary title: a ring named for the month (April) and part of the day (night) the sit began in")
        case (5, .morning): String(localized: "A May morning ring", comment: "A sit's summary title: a ring named for the month (May) and part of the day (morning) the sit began in")
        case (5, .afternoon): String(localized: "A May afternoon ring", comment: "A sit's summary title: a ring named for the month (May) and part of the day (afternoon) the sit began in")
        case (5, .evening): String(localized: "A May evening ring", comment: "A sit's summary title: a ring named for the month (May) and part of the day (evening) the sit began in")
        case (5, .night): String(localized: "A May night ring", comment: "A sit's summary title: a ring named for the month (May) and part of the day (night) the sit began in")
        case (6, .morning): String(localized: "A June morning ring", comment: "A sit's summary title: a ring named for the month (June) and part of the day (morning) the sit began in")
        case (6, .afternoon): String(localized: "A June afternoon ring", comment: "A sit's summary title: a ring named for the month (June) and part of the day (afternoon) the sit began in")
        case (6, .evening): String(localized: "A June evening ring", comment: "A sit's summary title: a ring named for the month (June) and part of the day (evening) the sit began in")
        case (6, .night): String(localized: "A June night ring", comment: "A sit's summary title: a ring named for the month (June) and part of the day (night) the sit began in")
        case (7, .morning): String(localized: "A July morning ring", comment: "A sit's summary title: a ring named for the month (July) and part of the day (morning) the sit began in")
        case (7, .afternoon): String(localized: "A July afternoon ring", comment: "A sit's summary title: a ring named for the month (July) and part of the day (afternoon) the sit began in")
        case (7, .evening): String(localized: "A July evening ring", comment: "A sit's summary title: a ring named for the month (July) and part of the day (evening) the sit began in")
        case (7, .night): String(localized: "A July night ring", comment: "A sit's summary title: a ring named for the month (July) and part of the day (night) the sit began in")
        case (8, .morning): String(localized: "An August morning ring", comment: "A sit's summary title: a ring named for the month (August) and part of the day (morning) the sit began in")
        case (8, .afternoon): String(localized: "An August afternoon ring", comment: "A sit's summary title: a ring named for the month (August) and part of the day (afternoon) the sit began in")
        case (8, .evening): String(localized: "An August evening ring", comment: "A sit's summary title: a ring named for the month (August) and part of the day (evening) the sit began in")
        case (8, .night): String(localized: "An August night ring", comment: "A sit's summary title: a ring named for the month (August) and part of the day (night) the sit began in")
        case (9, .morning): String(localized: "A September morning ring", comment: "A sit's summary title: a ring named for the month (September) and part of the day (morning) the sit began in")
        case (9, .afternoon): String(localized: "A September afternoon ring", comment: "A sit's summary title: a ring named for the month (September) and part of the day (afternoon) the sit began in")
        case (9, .evening): String(localized: "A September evening ring", comment: "A sit's summary title: a ring named for the month (September) and part of the day (evening) the sit began in")
        case (9, .night): String(localized: "A September night ring", comment: "A sit's summary title: a ring named for the month (September) and part of the day (night) the sit began in")
        case (10, .morning): String(localized: "An October morning ring", comment: "A sit's summary title: a ring named for the month (October) and part of the day (morning) the sit began in")
        case (10, .afternoon): String(localized: "An October afternoon ring", comment: "A sit's summary title: a ring named for the month (October) and part of the day (afternoon) the sit began in")
        case (10, .evening): String(localized: "An October evening ring", comment: "A sit's summary title: a ring named for the month (October) and part of the day (evening) the sit began in")
        case (10, .night): String(localized: "An October night ring", comment: "A sit's summary title: a ring named for the month (October) and part of the day (night) the sit began in")
        case (11, .morning): String(localized: "A November morning ring", comment: "A sit's summary title: a ring named for the month (November) and part of the day (morning) the sit began in")
        case (11, .afternoon): String(localized: "A November afternoon ring", comment: "A sit's summary title: a ring named for the month (November) and part of the day (afternoon) the sit began in")
        case (11, .evening): String(localized: "A November evening ring", comment: "A sit's summary title: a ring named for the month (November) and part of the day (evening) the sit began in")
        case (11, .night): String(localized: "A November night ring", comment: "A sit's summary title: a ring named for the month (November) and part of the day (night) the sit began in")
        case (12, .morning): String(localized: "A December morning ring", comment: "A sit's summary title: a ring named for the month (December) and part of the day (morning) the sit began in")
        case (12, .afternoon): String(localized: "A December afternoon ring", comment: "A sit's summary title: a ring named for the month (December) and part of the day (afternoon) the sit began in")
        case (12, .evening): String(localized: "A December evening ring", comment: "A sit's summary title: a ring named for the month (December) and part of the day (evening) the sit began in")
        case (12, .night): String(localized: "A December night ring", comment: "A sit's summary title: a ring named for the month (December) and part of the day (night) the sit began in")
        default: String(localized: "A new ring", comment: "A sit's summary title, should its month be out of range")
        }
    }
}
