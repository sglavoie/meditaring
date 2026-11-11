import Foundation

/// A steady sound under the sit, chosen per practice. Persisted as "pink@0.50", or "pink@0.50@5"
/// when it falls silent after five minutes.
struct BackgroundSound: Sendable, Equatable, RawRepresentable {
    enum Kind: String, CaseIterable, Identifiable, Sendable {
        case off
        case white, pink, brown, grey
        case bowl, bowlLarge, bowlSmall, bowlSet, bowlSung, bowlMeditation
        case tone60, tone125, tone250, tone500, tone1k, tone2k, tone4k, tone8k

        static let noises: [Kind] = [.white, .pink, .brown, .grey]
        static let bowls: [Kind] = [.bowl, .bowlLarge, .bowlSmall, .bowlSet, .bowlSung, .bowlMeditation]
        static let tones: [Kind] = [.tone60, .tone125, .tone250, .tone500, .tone1k, .tone2k, .tone4k, .tone8k]

        var id: String { rawValue }

        var isBowl: Bool { Self.bowls.contains(self) }

        /// Whether its bowls sit in a half circle around the listener with headphones, rather than in one place.
        var spreadsBowls: Bool { self == .bowlMeditation }

        /// The one bowl a lone bowl plays, nil for a set and everything else.
        var bowlShape: BowlShape? {
            switch self {
            case .bowl, .bowlSung: .medium
            case .bowlLarge: .large
            case .bowlSmall: .small
            default: nil
            }
        }

        /// The pitch of a pure tone, nil for everything else.
        var frequency: Double? {
            switch self {
            case .off, .white, .pink, .brown, .grey, .bowl, .bowlLarge, .bowlSmall, .bowlSet, .bowlSung, .bowlMeditation: nil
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
            case .off: String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen")
            case .white: String(localized: "White noise", comment: "Practice settings, Background sound picker: a sound's name")
            case .pink: String(localized: "Pink noise", comment: "Practice settings, Background sound picker: a sound's name")
            case .brown: String(localized: "Brown noise", comment: "Practice settings, Background sound picker: a sound's name")
            case .grey: String(localized: "Grey noise", comment: "Practice settings, Background sound picker: a sound's name")
            case .bowl: String(localized: "Singing bowl", comment: "A sound's name in a picker: the Singing bowl, as the background sound, the bell rung each minute or the sound of a return")
            case .bowlLarge: String(localized: "Large bowl", comment: "Practice settings, Background sound picker: a sound's name")
            case .bowlSmall: String(localized: "Small bowl", comment: "Practice settings, Background sound picker: a sound's name")
            case .bowlSet: String(localized: "Three bowls", comment: "Practice settings, Background sound picker: a sound's name")
            case .bowlSung: String(localized: "Sung bowl", comment: "Practice settings, Background sound picker: a bowl circled with a stick so it sings")
            case .bowlMeditation: String(localized: "Bowl meditation", comment: "Practice settings, Background sound picker: seven bowls played freely for the whole sit")
            default:
                frequency.map { $0 >= 1_000 ? "\(Int($0 / 1_000)) kHz" : "\(Int($0)) Hz" } ?? rawValue
            }
        }

        /// The sound's name as it reads mid-sentence, "brown noise for 5 min"; a tone's pitch
        /// ("500 Hz") reads the same anywhere.
        var titleInSentence: String {
            switch self {
            case .white: String(localized: "white noise", comment: "The White noise background sound, named mid-sentence in the line above a practice's lengths: 'white noise for 5 min'")
            case .pink: String(localized: "pink noise", comment: "The Pink noise background sound, named mid-sentence in the line above a practice's lengths: 'pink noise for 5 min'")
            case .brown: String(localized: "brown noise", comment: "The Brown noise background sound, named mid-sentence in the line above a practice's lengths: 'brown noise for 5 min'")
            case .grey: String(localized: "grey noise", comment: "The Grey noise background sound, named mid-sentence in the line above a practice's lengths: 'grey noise for 5 min'")
            case .bowl: String(localized: "singing bowl", comment: "A singing bowl, named mid-sentence in the line above a practice's lengths, as the background sound ('singing bowl for 5 min') or the minute bell ('singing bowl each minute')")
            case .bowlLarge: String(localized: "large bowl", comment: "The Large bowl background sound, named mid-sentence in the line above a practice's lengths: 'large bowl for 5 min'")
            case .bowlSmall: String(localized: "small bowl", comment: "The Small bowl background sound, named mid-sentence in the line above a practice's lengths: 'small bowl for 5 min'")
            case .bowlSet: String(localized: "three bowls", comment: "The Three bowls background sound, named mid-sentence in the line above a practice's lengths: 'three bowls for 5 min'")
            case .bowlSung: String(localized: "sung bowl", comment: "The Sung bowl background sound, named mid-sentence in the line above a practice's lengths: 'sung bowl for 5 min'")
            case .bowlMeditation: String(localized: "bowl meditation", comment: "The Bowl meditation background sound, named mid-sentence in the line above a practice's lengths: 'bowl meditation for 5 min'")
            default: title
            }
        }

        var detail: String? {
            switch self {
            case .white: String(localized: "Even across every pitch, like a fan or static.", comment: "Practice settings, Background sound picker: how White noise sounds")
            case .pink: String(localized: "Softer highs, like steady rain.", comment: "Practice settings, Background sound picker: how Pink noise sounds")
            case .brown: String(localized: "Deep and rumbling, like a waterfall or distant surf.", comment: "Practice settings, Background sound picker: how Brown noise sounds")
            case .grey: String(localized: "Shaped so every pitch sounds equally loud to the ear.", comment: "Practice settings, Background sound picker: how Grey noise sounds")
            case .bowl: String(localized: "Struck softly, then left to ring until it fades to silence, and struck again.", comment: "Practice settings, Background sound picker: how the Singing bowl sounds")
            case .bowlLarge: String(localized: "A deep, slow hum that rings for most of a minute before it's struck again.", comment: "Practice settings, Background sound picker: how the Large bowl sounds")
            case .bowlSmall: String(localized: "Brighter and quicker to fade, struck a little more often.", comment: "Practice settings, Background sound picker: how the Small bowl sounds")
            case .bowlSet: String(localized: "A low, a middle and a high bowl, struck in turn, never quite in rhythm.", comment: "Practice settings, Background sound picker: how Three bowls sounds")
            case .bowlSung: String(localized: "Circled with a wooden stick, so it sings without a break.", comment: "Practice settings, Background sound picker: how the Sung bowl sounds")
            case .bowlMeditation:
                String(localized: "Seven bowls, large to small, played freely for the whole sit: always in tune, never a loop, with room to fall silent.", comment: "Practice settings, Background sound picker: how the Bowl meditation sounds")
            default: nil
            }
        }

        /// Loudness at full volume, as an RMS level. Tones are kept below noise, and the
        /// highest ones lower still, since a pure high tone is piercing. A struck bowl is set by its
        /// strikes, which peak far above its average: about 16 times for a bowl alone, with its
        /// silences, and 8 for a set. They land near the closing bell's peak at full volume, never
        /// far over it. A meditation's peaks stand further above its average, as it has long silences,
        /// so it's set to peak like the set. A sung bowl is far steadier.
        var level: Double {
            switch self {
            case .off: 0
            case .white, .pink, .brown, .grey: 0.18
            case .bowl, .bowlLarge, .bowlSmall: 0.016
            case .bowlSet: 0.03
            case .bowlMeditation: 0.02
            case .bowlSung: 0.08
            case .tone4k, .tone8k: 0.06
            default: 0.1
            }
        }
    }

    static let defaultVolume = 0.5

    var kind: Kind = .off
    /// 0...1, as set on the slider.
    var volume = defaultVolume
    /// Minutes into the sit after which the sound fades away for good, leaving the rest in
    /// silence. Nil plays it for the whole sit.
    var fadeAfter: Int?

    /// The choices offered for `fadeAfter`.
    static let fadeChoices = [2, 5, 10, 15, 20]

    static func storageKey(_ mode: SessionMode) -> String { "backgroundSound.\(mode.rawValue)" }

    init(kind: Kind = .off, volume: Double = defaultVolume, fadeAfter: Int? = nil) {
        self.kind = kind
        self.volume = min(1, max(0, volume))
        self.fadeAfter = fadeAfter.flatMap { $0 > 0 ? $0 : nil }
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: "@")
        guard parts.count == 2 || parts.count == 3, let kind = Kind(rawValue: String(parts[0])),
              let volume = Double(parts[1]) else { return nil }
        var fadeAfter: Int?
        if parts.count == 3 {
            guard let minutes = Int(parts[2]) else { return nil }
            fadeAfter = minutes
        }
        self.init(kind: kind, volume: volume, fadeAfter: fadeAfter)
    }

    var rawValue: String {
        let base = "\(kind.rawValue)@\(String(format: "%.2f", volume))"
        return fadeAfter.map { "\(base)@\($0)" } ?? base
    }

    var isOn: Bool { kind != .off && volume > 0 }

    /// What one sample of normalized sound is multiplied by. Squared, so the slider feels even to the ear.
    var amplitude: Double { kind.level * volume * volume }
}
