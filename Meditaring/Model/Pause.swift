import Foundation

/// Why a sit was paused.
enum PauseCause: String, Sendable, Equatable, CaseIterable {
    /// The meditator paused with a two-finger tap.
    case you
    /// The system took the audio: a phone call, Siri, an alarm.
    case interruption
    /// The headphones carrying the sit were disconnected.
    case headphones

    /// Unknown raw values (from a later version) read as a pause the meditator made.
    init(stored: String) {
        self = PauseCause(rawValue: stored) ?? .you
    }

    var title: String {
        switch self {
        case .you: "You paused"
        case .interruption: "A call or Siri"
        case .headphones: "Headphones disconnected"
        }
    }
}

/// One interruption of a sit.
struct SitPause: Sendable, Equatable {
    /// Seconds of the sit already sat when the pause began.
    var offset: Double
    /// How long the pause lasted, by the wall clock.
    var seconds: Double
    var cause: PauseCause
}
