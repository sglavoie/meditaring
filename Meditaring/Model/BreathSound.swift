import Foundation

/// What a paced breath sounds like, chosen per practice: the synthesized tones, a person
/// breathing calmly in time with it, or no sound at all, only a tap at each step.
enum BreathSound: String, CaseIterable, Identifiable, Sendable {
    case tones, human, haptics

    static func storageKey(_ mode: SessionMode) -> String { "breathSound.\(mode.rawValue)" }

    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> BreathSound {
        playable(defaults.string(forKey: storageKey(mode)).flatMap(BreathSound.init(rawValue:)) ?? .tones)
    }

    /// `sound`, or the tones in place of Haptics synced from an iPhone to a device with none, so the
    /// breath is never left with nothing to follow.
    static func playable(_ sound: BreathSound, haptics: Bool = Hardware.hasHaptics) -> BreathSound {
        sound.isHeard || haptics ? sound : .tones
    }

    /// `@AppStorage` key for how loud the breathing is, 0...1, kept per practice.
    static func volumeKey(_ mode: SessionMode) -> String { "breathVolume.\(mode.rawValue)" }

    static func volume(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Double {
        defaults.object(forKey: volumeKey(mode)) as? Double ?? defaultVolume
    }

    static let defaultVolume = 0.6

    /// The recordings are levelled to about -28 LUFS. At the default volume a breath then sits
    /// near the tones it replaces, and well under the closing bell.
    static func level(volume: Double) -> Double { 0.9 * min(1, max(0, volume)) }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tones: String(localized: "Tones", comment: "Practice settings, Breath cue picker: a gliding tone follows the breath")
        case .human: String(localized: "Human breath", comment: "Practice settings, Breath cue picker: a recorded person breathing")
        case .haptics: String(localized: "Haptics", comment: "Practice settings, Breath cue picker: taps only, no sound")
        }
    }

    var detail: String {
        switch self {
        case .tones: String(localized: "A soft tone rises as you breathe in and falls as you breathe out.", comment: "Practice settings, Breath cue picker: what Tones does")
        case .human: String(localized: "Someone breathing calmly beside you, in time with your counts.", comment: "Practice settings, Breath cue picker: what Human breath does")
        case .haptics: String(localized: "No sound for the breath: the phone taps each step, so you can feel where it is.", comment: "Practice settings, Breath cue picker: what Haptics does")
        }
    }

    /// Whether the breath is heard. Felt only, it leaves the bells, returns and voice as they are.
    var isHeard: Bool { self != .haptics }

    /// The choices a practice offers: the human breath only once the app has recordings for it,
    /// and Haptics only where the device has them.
    static func offered(recordings: Bool, haptics: Bool = Hardware.hasHaptics) -> [BreathSound] {
        allCases.filter { ($0 != .human || recordings) && ($0 != .haptics || haptics) }
    }
}
