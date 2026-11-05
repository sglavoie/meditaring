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
    func timing(box: BoxTiming = BoxTiming(), sigh: SighTiming = SighTiming()) -> String? {
        switch self {
        case .natural: nil
        case .cyclicSigh: sigh.rawValue
        case .box: box.rawValue
        }
    }

    /// A sit's stored timing, filled in for sits saved before the mode's timing could change:
    /// every cyclic sigh then was 3 in, 6 out. Nil when the mode has no timing.
    func storedTiming(_ timing: String) -> String? {
        if !timing.isEmpty { return timing }
        return self == .cyclicSigh ? SighTiming().rawValue : nil
    }

    /// How a stored timing reads on screen, e.g. "4 · 4 · 4 · 4 s" or "3 + 1 in · 6 out s".
    func timingLabel(_ timing: String) -> String? {
        switch self {
        case .natural: nil
        case .cyclicSigh: SighTiming(rawValue: timing).map { "\($0.inhale) + \(SighTiming.topUp) in · \($0.exhale) out s" }
        case .box: BoxTiming(rawValue: timing).map { "\($0.inhale) · \($0.holdIn) · \($0.exhale) · \($0.holdOut) s" }
        }
    }

    /// The paced breath, or nil when the meditator breathes however they like.
    /// `box` and `sigh` are the meditator's own timings for those modes.
    func pattern(box: BoxTiming = BoxTiming(), sigh: SighTiming = SighTiming()) -> BreathPattern? {
        switch self {
        case .natural: nil
        case .cyclicSigh: .cyclicSigh(sigh)
        case .box: .box(box)
        }
    }
}
