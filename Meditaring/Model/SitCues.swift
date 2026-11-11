import Foundation

/// How a sit carries its cues: sound with haptics under it (the default), sound alone, or
/// haptics alone. Chosen once in Settings for every practice.
///
/// Kept as two switches in storage, `hapticsOnlyKey` and `soundOnlyKey`, so
/// the haptics-only setting saved before there was a third choice carries over as it was.
/// Haptics only wins if both are ever set.
enum SitCues: String, CaseIterable, Identifiable, Sendable {
    case soundAndHaptics, soundOnly, hapticsOnly

    /// `@AppStorage` key for replacing every sound with haptics.
    static let hapticsOnlyKey = "hapticsOnly"
    /// `@AppStorage` key for sits that play sound with no haptics under it.
    static let soundOnlyKey = "soundOnly"

    init(hapticsOnly: Bool, soundOnly: Bool) {
        self = hapticsOnly ? .hapticsOnly : soundOnly ? .soundOnly : .soundAndHaptics
    }

    static func saved(defaults: UserDefaults = .standard) -> SitCues {
        SitCues(hapticsOnly: defaults.bool(forKey: hapticsOnlyKey),
                soundOnly: defaults.bool(forKey: soundOnlyKey))
    }

    /// Whether the sit is silent, felt only.
    var isHapticsOnly: Bool { self == .hapticsOnly }
    /// Whether the sit is heard only, with no taps under the sound.
    var isSoundOnly: Bool { self == .soundOnly }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .soundAndHaptics: String(localized: "Sound and haptics", comment: "Settings, Sound & haptics: what marks a sit, sounds with taps under them")
        case .soundOnly: String(localized: "Sound only", comment: "Settings, Sound & haptics: what marks a sit, sounds without taps")
        case .hapticsOnly: String(localized: "Haptics only", comment: "Settings, Sound & haptics: what marks a sit, taps without sounds")
        }
    }
}
