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

    /// The choices this device can play: Vibration only where there are haptics to feel it.
    static func available(haptics: Bool = Hardware.hasHaptics) -> [ReturnSound] {
        haptics ? allCases : allCases.filter(\.isHeard)
    }

    /// `sound`, or the standard one in place of a Vibration synced from an iPhone to a device with
    /// no haptics.
    static func playable(_ sound: ReturnSound, haptics: Bool = Hardware.hasHaptics) -> ReturnSound {
        sound.isHeard || haptics ? sound : standard
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chime: String(localized: "Chime", comment: "A sound's name in a picker: the Chime, as the bell rung each minute or the sound of a return")
        case .softBell: String(localized: "Soft bell", comment: "A sound's name in a picker: the Soft bell, as the bell rung each minute or the sound of a return")
        case .tingsha: String(localized: "Tingsha", comment: "A sound's name in a picker: the Tingsha (two small cymbals), as the bell rung each minute or the sound of a return")
        case .bowl: String(localized: "Singing bowl", comment: "A sound's name in a picker: the Singing bowl, as the background sound, the bell rung each minute or the sound of a return")
        case .crystalBowl: String(localized: "Crystal bowl", comment: "Settings, Return sound picker: a sound's name")
        case .vibration: String(localized: "Vibration", comment: "Settings, Return sound picker: no sound, a vibration only")
        }
    }

    var detail: String {
        switch self {
        case .chime: String(localized: "Two bright notes, A and E, gone in a moment.", comment: "Settings, Return sound picker: how the Chime sounds")
        case .softBell: String(localized: "A small bell on A, struck gently, fading slowly away.", comment: "Settings, Return sound picker: how the Soft bell sounds")
        case .tingsha: String(localized: "Two small cymbals touched together: high, shimmering slowly away.", comment: "Settings, Return sound picker: how the Tingsha sounds")
        case .bowl: String(localized: "A small bowl struck once, wavering as it rings out.", comment: "Settings, Return sound picker: how the Singing bowl sounds")
        case .crystalBowl: String(localized: "One pure, round note on G that thins out slowly to silence.", comment: "Settings, Return sound picker: how the Crystal bowl sounds")
        case .vibration: String(localized: "No sound: a firm tap, then a soft buzz fading away under your hand.", comment: "Settings, Return sound picker: how the Vibration feels")
        }
    }
}

/// How a return, or a return taken back, reaches the meditator in a running sit.
enum ReturnCue: Equatable {
    /// Its sound plays: two falling notes for an undo.
    case heard
    /// The sit is silent or face down, so it's felt as taps instead.
    case felt
    /// Vibration is the return sound: felt whether the sit is silent or not.
    case fading

    init(returnHeard: Bool, silenced: Bool) {
        self = !returnHeard ? .fading : silenced ? .felt : .heard
    }
}
