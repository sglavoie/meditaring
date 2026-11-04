import Foundation

/// How a sit is paced. Each mode grows its own tree, and every sit also grows the global one.
enum SessionMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// No pattern: only the session length is set. The default.
    case natural
    /// Two inhales and one long exhale, cued by sound and haptics.
    case cyclicSigh
    /// In, hold, out, hold, each for a count the meditator sets.
    case box

    static let `default` = SessionMode.natural

    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: "Natural breath"
        case .cyclicSigh: "Cyclic sigh"
        case .box: "Box breathing"
        }
    }

    var symbol: String {
        switch self {
        case .natural: "wind"
        case .cyclicSigh: "arrow.up.arrow.down"
        case .box: "arrow.clockwise.square"
        }
    }

    /// The settings worth telling sits apart by, as stored on a `Sit`. Nil for modes without any.
    func timing(box: BoxTiming = BoxTiming()) -> String? {
        switch self {
        case .natural, .cyclicSigh: nil
        case .box: box.rawValue
        }
    }

    /// How a stored timing reads on screen, e.g. "4 · 4 · 4 · 4 s".
    func timingLabel(_ timing: String) -> String? {
        switch self {
        case .natural, .cyclicSigh: nil
        case .box: BoxTiming(rawValue: timing).map { "\($0.inhale) · \($0.holdIn) · \($0.exhale) · \($0.holdOut) s" }
        }
    }

    /// The paced breath, or nil when the meditator breathes however they like.
    /// `box` is the meditator's own timing for box breathing.
    func pattern(box: BoxTiming = BoxTiming()) -> BreathPattern? {
        switch self {
        case .natural: nil
        case .cyclicSigh: .cyclicSigh()
        case .box: .box(box)
        }
    }
}
