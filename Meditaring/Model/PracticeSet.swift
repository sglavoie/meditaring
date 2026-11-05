import Foundation

/// Which practices get a page on the home screen, and in what order. Stores the ones turned
/// off, so a mode added in a later version shows up on its own. Persisted as "box,cyclicSigh",
/// followed by ";" and the order once the meditator has changed it: "box;openAwareness,natural,…".
/// At least one practice always stays on, or there would be no way to begin a sit.
struct PracticeSet: Sendable, Equatable, RawRepresentable {
    static let storageKey = "hiddenPractices"

    private(set) var hidden: Set<SessionMode> = []
    /// Every practice, on or off, in the order the meditator chose. A practice the stored order
    /// doesn't know, such as one added in a later version, comes at the end.
    private(set) var ordered: [SessionMode] = SessionMode.allCases

    init() {}

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        hidden = Set(Self.modes(parts.first ?? ""))
        if enabled.isEmpty { hidden = [] }
        if parts.count > 1 {
            var seen = Set<SessionMode>()
            let stored = Self.modes(parts[1]).filter { seen.insert($0).inserted }
            ordered = stored + SessionMode.allCases.filter { !seen.contains($0) }
        }
    }

    private static func modes(_ list: Substring) -> [SessionMode] {
        list.split(separator: ",").compactMap { SessionMode(rawValue: String($0)) }
    }

    var rawValue: String {
        let hiddenList = ordered.filter(hidden.contains).map(\.rawValue).joined(separator: ",")
        if ordered == SessionMode.allCases { return hiddenList }
        return hiddenList + ";" + ordered.map(\.rawValue).joined(separator: ",")
    }

    /// The practices that are on, in the meditator's order.
    var enabled: [SessionMode] { ordered.filter { !hidden.contains($0) } }

    func isEnabled(_ mode: SessionMode) -> Bool { !hidden.contains(mode) }

    /// Whether this practice can be turned off: not when it is the last one on.
    func canDisable(_ mode: SessionMode) -> Bool { !isEnabled(mode) || enabled.count > 1 }

    /// Turns a practice on or off. Turning off the last one on does nothing.
    mutating func set(_ mode: SessionMode, enabled isOn: Bool) {
        if isOn {
            hidden.remove(mode)
        } else if canDisable(mode) {
            hidden.insert(mode)
        }
    }

    /// Moves practices within `ordered`, as a list's `onMove` reports it.
    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { ordered[$0] }
        let insertAt = destination - source.count { $0 < destination }
        for index in source.reversed() { ordered.remove(at: index) }
        ordered.insert(contentsOf: moving, at: insertAt)
    }

    /// Puts the practices back in their usual order, leaving which are on as it is.
    mutating func resetOrder() { ordered = SessionMode.allCases }

    var hasCustomOrder: Bool { ordered != SessionMode.allCases }
}
