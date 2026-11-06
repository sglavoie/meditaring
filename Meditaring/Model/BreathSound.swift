import Foundation

/// What a paced breath sounds like, chosen per practice: the synthesized tones, or a person
/// breathing calmly in time with it.
enum BreathSound: String, CaseIterable, Identifiable, Sendable {
    case tones, human

    static func storageKey(_ mode: SessionMode) -> String { "breathSound.\(mode.rawValue)" }

    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> BreathSound {
        defaults.string(forKey: storageKey(mode)).flatMap(BreathSound.init(rawValue:)) ?? .tones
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
        case .tones: "Tones"
        case .human: "Human breath"
        }
    }

    var detail: String {
        switch self {
        case .tones: "A soft tone rises as you breathe in and falls as you breathe out."
        case .human: "Someone breathing calmly beside you, in time with your counts."
        }
    }
}
