import Foundation

/// What a tree can do that nothing on screen says: each is told once, in the line under the tree,
/// as the sits that make it worth knowing build up. One a day at most, never again once it's been
/// shown or the gesture has been found, and nothing to dismiss.
enum TreeHint: String, CaseIterable, Sendable {
    case tapRing, replay, explore

    /// `@AppStorage` key for the hints already told or found, and for the day the last was told.
    static let seenKey = "treeHintsSeen"
    static let shownAtKey = "treeHintShownAt"

    /// How long the line stays under the tree.
    static let showsForSeconds = 7.0
    /// How long after the tree comes into view the line comes in, so a tree carried home lands first.
    static let delaySeconds = 2.5

    /// The sits kept before it's worth telling: a ring to tap needs a few, a replay a few more,
    /// and looking up close is best with a tree to look into.
    var afterSits: Int {
        switch self {
        case .tapRing: 2
        case .replay: 5
        case .explore: 10
        }
    }

    var line: String {
        switch self {
        case .tapRing: String(localized: "Tap a ring to see the day it grew.", comment: "Home, a one-time hint under the tree")
        case .replay: String(localized: "Hold the tree to watch it grow again.", comment: "Home, a one-time hint under the tree")
        case .explore: String(localized: "The tree's mark, top right, opens it up close.", comment: "Home, a one-time hint under the tree: the small mark at the tree's top right opens Explore")
        }
    }

    /// The hint to tell now, if any: the first not yet told or found that the sits have earned,
    /// and none on a day one was already told.
    static func next(sitsKept: Int, seen: Set<TreeHint>, lastShown: Date?, now: Date = .now,
                     calendar: Calendar = .current) -> TreeHint? {
        if let lastShown, calendar.isDate(lastShown, inSameDayAs: now) { return nil }
        return allCases.first { !seen.contains($0) && sitsKept >= $0.afterSits }
    }

    /// The hints kept as "tapRing,replay".
    static func decode(_ raw: String) -> Set<TreeHint> {
        Set(raw.split(separator: ",").compactMap { TreeHint(rawValue: String($0)) })
    }

    static func encode(_ hints: Set<TreeHint>) -> String {
        allCases.filter(hints.contains).map(\.rawValue).joined(separator: ",")
    }
}
