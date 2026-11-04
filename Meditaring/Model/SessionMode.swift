import Foundation

/// How a sit is paced. Each mode grows its own tree, and every sit also grows the global one.
enum SessionMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// No pattern: only the session length is set. The default.
    case natural
    /// Two inhales and one long exhale, cued by sound and haptics.
    case cyclicSigh

    static let `default` = SessionMode.natural

    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: "Natural breath"
        case .cyclicSigh: "Cyclic sigh"
        }
    }

    var symbol: String {
        switch self {
        case .natural: "wind"
        case .cyclicSigh: "arrow.up.arrow.down"
        }
    }

    /// The paced breath, or nil when the meditator breathes however they like.
    var pattern: BreathPattern? {
        switch self {
        case .natural: nil
        case .cyclicSigh: BreathPattern()
        }
    }
}
