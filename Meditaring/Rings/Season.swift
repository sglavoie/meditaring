import Foundation

/// Where a date falls in the growing year, as a real trunk records it: wood laid down in late
/// spring and summer is pale earlywood, wood laid down towards winter is dark latewood. A year of
/// rings then shows the soft light and dark banding of real wood.
enum Season {
    /// Regions mostly south of the equator, where summer comes at the turn of the year.
    private static let southern: Set<String> = [
        "AR", "AU", "BO", "BR", "BW", "CL", "FJ", "LS", "MG", "MU", "MW", "MZ", "NA", "NC", "NZ", "PE",
        "PF", "PY", "SZ", "UY", "ZA", "ZM", "ZW",
    ]

    /// Whether summer falls at the turn of the year where this phone is set.
    static func isSouthern(_ locale: Locale = .current) -> Bool {
        locale.region.map { southern.contains($0.identifier) } ?? false
    }

    /// From -1 (deep winter, darkest latewood) to 1 (midsummer, palest earlywood).
    /// Peaks around the summer solstice and bottoms out around the winter one.
    static func warmth(of date: Date, southern: Bool = Season.isSouthern(), calendar: Calendar = .current) -> Double {
        let day = Double(calendar.ordinality(of: .day, in: .year, for: date) ?? 172)
        // About 21 June, day 172 of the year.
        let phase = 2 * Double.pi * (day - 172) / 365.25
        return southern ? -cos(phase) : cos(phase)
    }
}
