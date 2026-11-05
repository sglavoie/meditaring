import Foundation

/// A steady sound under the whole sit, chosen per practice. Persisted as "pink@0.50".
struct BackgroundSound: Sendable, Equatable, RawRepresentable {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        case off
        case white, pink, brown, grey
        case tone60, tone125, tone250, tone500, tone1k, tone2k, tone4k, tone8k

        static let noises: [Kind] = [.white, .pink, .brown, .grey]
        static let tones: [Kind] = [.tone60, .tone125, .tone250, .tone500, .tone1k, .tone2k, .tone4k, .tone8k]

        var id: String { rawValue }

        /// The pitch of a pure tone, nil for noise and silence.
        var frequency: Double? {
            switch self {
            case .off, .white, .pink, .brown, .grey: nil
            case .tone60: 60
            case .tone125: 125
            case .tone250: 250
            case .tone500: 500
            case .tone1k: 1_000
            case .tone2k: 2_000
            case .tone4k: 4_000
            case .tone8k: 8_000
            }
        }

        var title: String {
            switch self {
            case .off: "Off"
            case .white: "White noise"
            case .pink: "Pink noise"
            case .brown: "Brown noise"
            case .grey: "Grey noise"
            default:
                frequency.map { $0 >= 1_000 ? "\(Int($0 / 1_000)) kHz" : "\(Int($0)) Hz" } ?? rawValue
            }
        }

        var detail: String? {
            switch self {
            case .white: "Even across every pitch, like a fan or static."
            case .pink: "Softer highs, like steady rain."
            case .brown: "Deep and rumbling, like a waterfall or distant surf."
            case .grey: "Shaped so every pitch sounds equally loud to the ear."
            default: nil
            }
        }

        /// Loudness at full volume, as an RMS level. Tones are kept below noise, and the
        /// highest ones lower still, since a pure high tone is piercing.
        var level: Double {
            switch self {
            case .off: 0
            case .white, .pink, .brown, .grey: 0.18
            case .tone4k, .tone8k: 0.06
            default: 0.1
            }
        }
    }

    static let defaultVolume = 0.5

    var kind: Kind = .off
    /// 0...1, as set on the slider.
    var volume = defaultVolume

    static func storageKey(_ mode: SessionMode) -> String { "backgroundSound.\(mode.rawValue)" }

    init(kind: Kind = .off, volume: Double = defaultVolume) {
        self.kind = kind
        self.volume = min(1, max(0, volume))
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: "@")
        guard parts.count == 2, let kind = Kind(rawValue: String(parts[0])),
              let volume = Double(parts[1]) else { return nil }
        self.init(kind: kind, volume: volume)
    }

    var rawValue: String { "\(kind.rawValue)@\(String(format: "%.2f", volume))" }

    var isOn: Bool { kind != .off && volume > 0 }

    /// What one sample of normalized sound is multiplied by. Squared, so the slider feels even to the ear.
    var amplitude: Double { kind.level * volume * volume }
}
