import Foundation

/// The sound a return makes in a sit, chosen once for every practice in Settings, or a vibration
/// in its place. Each sound is synthesized once, when the sit begins, and played back at every
/// return. All but the chime ring out slowly, so coming back can mean following the sound all
/// the way to silence.
///
/// All of them keep to the app's one key, C major pentatonic, so a return never clashes with the
/// closing bell or the summary's tune.
enum ReturnSound: String, CaseIterable, Identifiable, Sendable {
    case chime, softBell, tingsha, bowl, crystalBowl, vibration

    /// Whether a return is heard; a vibration is only felt.
    var isHeard: Bool { self != .vibration }

    /// What every sit used before there was a choice.
    static let standard = ReturnSound.chime

    static let storageKey = "returnSound"

    static func saved(defaults: UserDefaults = .standard) -> ReturnSound {
        defaults.string(forKey: storageKey).flatMap(ReturnSound.init(rawValue:)) ?? standard
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chime: "Chime"
        case .softBell: "Soft bell"
        case .tingsha: "Tingsha"
        case .bowl: "Singing bowl"
        case .crystalBowl: "Crystal bowl"
        case .vibration: "Vibration"
        }
    }

    var detail: String {
        switch self {
        case .chime: "Two bright notes, A and E, gone in a moment."
        case .softBell: "A small bell on A, struck gently, fading slowly away."
        case .tingsha: "Two small cymbals touched together: high, shimmering slowly away."
        case .bowl: "A small bowl struck once, wavering as it rings out."
        case .crystalBowl: "One pure, round note on G that thins out slowly to silence."
        case .vibration: "No sound: a firm tap, then a soft buzz fading away under your hand."
        }
    }
}
