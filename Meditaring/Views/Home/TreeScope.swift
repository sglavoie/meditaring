import SwiftUI

/// Which tree a home page shows: every sit, or the sits of one mode.
enum TreeScope: Hashable, Identifiable {
    case all
    case mode(SessionMode)

    /// The tree of all practice first, then one page per practice that's on.
    static func pages(for practices: PracticeSet) -> [TreeScope] {
        [.all] + practices.enabled.map(TreeScope.mode)
    }

    var mode: SessionMode? {
        if case .mode(let mode) = self { mode } else { nil }
    }

    var title: String { mode?.title ?? String(localized: "All practice", comment: "The tree of every practice together, as a title or a choice") }

    var id: String { storageKey }

    /// For `@AppStorage`, which can't hold an enum with associated values.
    var storageKey: String { mode?.rawValue ?? "all" }

    /// A practice that's off has no page, so it opens on the tree of all practice instead.
    init(storageKey: String, practices: PracticeSet = PracticeSet()) {
        self = SessionMode(rawValue: storageKey).map(TreeScope.mode) ?? (storageKey == "all" ? .all : .mode(.default))
        if let mode, !practices.isEnabled(mode) { self = .all }
    }
}

/// Where each page's tree is on screen. A plain reference, so writing to it never redraws the home screen.
final class TreeFrames {
    private var frames: [TreeScope: CGRect] = [:]

    subscript(scope: TreeScope) -> CGRect? {
        get { frames[scope] }
        set { frames[scope] = newValue }
    }
}
