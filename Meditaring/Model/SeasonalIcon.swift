import UIKit

/// The app icon can follow the seasons: the same mark on a green spring night, a warm summer one,
/// turned amber in autumn and frosted in winter. Off by default, since iOS says so with an alert
/// each time the icon changes, four times a year.
enum SeasonalIcon {
    /// `@AppStorage` key for following the seasons.
    static let key = "iconFollowsSeasons"

    enum Quarter: String, CaseIterable, Sendable {
        case spring, summer, autumn, winter

        /// The icon's name in the asset catalog.
        var iconName: String { "AppIcon-" + rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }

    /// The season a date falls in, by the month: March to May is spring in the north, and autumn
    /// south of the equator.
    static func quarter(of date: Date, southern: Bool = Season.isSouthern(), calendar: Calendar = .current) -> Quarter {
        let month = calendar.component(.month, from: date)
        let shifted = southern ? (month + 5) % 12 + 1 : month
        return switch shifted {
        case 3...5: .spring
        case 6...8: .summer
        case 9...11: .autumn
        default: .winter
        }
    }

    /// The alternate icon to show: the season's, or nil for the app's own.
    static func iconName(following: Bool, on date: Date = .now, southern: Bool = Season.isSouthern()) -> String? {
        following ? quarter(of: date, southern: southern).iconName : nil
    }

    /// Changes the icon only when it isn't already the one wanted, so iOS's alert comes only with a new season.
    @MainActor
    static func apply(following: Bool) {
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.applicationState == .active else { return }
        let wanted = iconName(following: following)
        guard app.alternateIconName != wanted else { return }
        // Sendable, so it isn't bound to the main actor: UIKit may call it off the main thread,
        // and a main-actor closure there traps.
        app.setAlternateIconName(wanted) { @Sendable _ in }
    }
}
