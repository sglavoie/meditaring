import Foundation

/// Which practices get a page on the home screen. Stores the ones turned off, so a mode
/// added in a later version shows up on its own. Persisted as "box,cyclicSigh".
/// At least one practice always stays on, or there would be no way to begin a sit.
struct PracticeSet: Sendable, Equatable, RawRepresentable {
    static let storageKey = "hiddenPractices"

    private(set) var hidden: Set<SessionMode> = []

    init() {}

    init?(rawValue: String) {
        let modes = rawValue.split(separator: ",").compactMap { SessionMode(rawValue: String($0)) }
        hidden = Set(modes)
        if enabled.isEmpty { hidden = [] }
    }

    var rawValue: String {
        SessionMode.allCases.filter(hidden.contains).map(\.rawValue).joined(separator: ",")
    }

    /// The practices that are on, in their usual order.
    var enabled: [SessionMode] { SessionMode.allCases.filter { !hidden.contains($0) } }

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
}
