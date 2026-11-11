import Foundation

/// The container the app shares with its widgets: the latest picture of the tree, its totals,
/// and a sit asked for from Siri, Shortcuts or Control Center.
enum AppGroup {
    /// From the Info.plist, so the dev variant shares its own group. Nil when the build has none.
    static var id: String? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "MeditaringAppGroup") as? String
        return raw.flatMap { $0.isEmpty || $0.contains("$(") ? nil : $0 }
    }

    /// The shared defaults, or the app's own when there's no group, so the app alone still works.
    static var defaults: UserDefaults {
        id.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    static var treeImageURL: URL? {
        id.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }?
            .appending(path: "tree.png")
    }

    /// The same tree drawn as a slice of wood under a lamp, for StandBy on the bedside table at night.
    static var treeLampImageURL: URL? {
        id.flatMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }?
            .appending(path: "tree-lamp.png")
    }
}

/// What the widgets say beside the tree, worked out by the app in its own words.
struct TreeSummary: Codable, Equatable, Sendable {
    var sits: Int
    /// "4 h 10 min of practice".
    var practiceTime: String
    /// "22 sits · 61 returns".
    var counts: String
    var lastSitAt: Date?

    static let key = "treeSummary"

    static func load(from defaults: UserDefaults = AppGroup.defaults) -> TreeSummary? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(TreeSummary.self, from: $0) }
    }

    func save(to defaults: UserDefaults = AppGroup.defaults) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key)
    }

    /// "Sat today", "Last sat yesterday", "Last sat Tuesday", or nothing for a sit long ago:
    /// the widget invites a sit, it never counts the days missed.
    func lastSatLine(now: Date = .now, calendar: Calendar = .current) -> String? {
        guard let lastSitAt else { return nil }
        if calendar.isDate(lastSitAt, inSameDayAs: now) { return String(localized: "Sat today", comment: "Widgets, under the tree: a sit was kept today") }
        if calendar.isDateInYesterday(lastSitAt) { return String(localized: "Last sat yesterday", comment: "Widgets, under the tree: the last sit was yesterday") }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastSitAt),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        guard days < 7 else { return nil }
        return String(localized: "Last sat \(lastSitAt.formatted(.dateTime.weekday(.wide)))", comment: "Widgets, under the tree: the day of the week of the last sit, within the past week, e.g. 'Last sat Tuesday'")
    }
}
