import Foundation

/// The pitches the breath tones glide between, shared by the cyclic sigh and box breathing.
/// Breathing in glides from `start` to `end`; breathing out glides back down to `start`.
/// A hold rests where the breath left off, and the cyclic sigh's top-up sips a whole tone above `end`.
/// The glide plays as a soft "shh" (the sound a new install hears), a sine wave, a hum or a breathy flute.
/// Persisted as "start,end" in whole hertz for the wave, or "start,end,shh" and so on for the others.
struct BreathTones: Sendable, Equatable, RawRepresentable {
    static let storageKey = "breathTones"
    static let range = 40...1_000

    /// What the glide sounds like. The pitches and their glide are the same for either.
    enum Sound: String, CaseIterable, Identifiable, Sendable {
        case shh, wave, hum, flute

        var id: String { rawValue }

        var title: String {
            switch self {
            case .wave: String(localized: "Wave", comment: "Settings, Breath tones, Sound picker: a pure tone")
            case .shh: String(localized: "Shh", comment: "Settings, Breath tones, Sound picker: a soft breath of noise, like a whispered 'shh'")
            case .hum: String(localized: "Hum", comment: "Settings, Breath tones, Sound picker: a hummed tone")
            case .flute: String(localized: "Flute", comment: "Settings, Breath tones, Sound picker: a flute-like tone")
            }
        }
    }

    /// The shh is a band of breathy noise this many times the pitch, three octaves up, where a
    /// whispered "shh" lives. Down at the pitch itself, noise only rumbles.
    static let shhRatio = 8.0

    /// G3, where the tones have always started.
    var start = 196
    /// D4, a fifth above, where they've always peaked.
    var end = 294
    /// The shh, closest to the sound of a breath. A wave saved before it was the default stays a wave:
    /// a saved value with no sound has always meant one.
    var sound = Sound.shh

    init() {}

    init(start: Int, end: Int, sound: Sound = .wave) {
        self.start = Self.clamped(start)
        self.end = Self.clamped(end)
        self.sound = sound
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2 || parts.count == 3,
              let start = Int(parts[0]), let end = Int(parts[1]),
              Self.range.contains(start), Self.range.contains(end) else { return nil }
        let sound = parts.count == 3 ? Sound(rawValue: String(parts[2])) : .wave
        guard let sound else { return nil }
        self.init(start: start, end: end, sound: sound)
    }

    var rawValue: String { sound == .wave ? "\(start),\(end)" : "\(start),\(end),\(sound.rawValue)" }

    /// Whether the pitches are the ones the tones have always had, whatever the sound.
    var hasDefaultPitches: Bool { start == Self().start && end == Self().end }

    static func saved(defaults: UserDefaults = .standard) -> BreathTones {
        defaults.string(forKey: storageKey).flatMap(BreathTones.init(rawValue:)) ?? BreathTones()
    }

    static func clamped(_ hertz: Int) -> Int {
        min(range.upperBound, max(range.lowerBound, hertz))
    }

    /// The top-up's pitch: a whole tone above the end of the inhale.
    static let topUpRatio = pow(2, 2.0 / 12)

    /// The pitch at `progress` (0...1) through a step of `phase`, or nil for a phase without a tone.
    /// Glides are even in pitch, not in hertz, so a wide range doesn't rush through its low notes.
    func frequency(_ phase: BreathPhase, progress p: Double) -> Double? {
        let start = Double(start), end = Double(end)
        switch phase {
        case .inhale: return Self.glide(from: start, to: end, p)
        case .topUp: return end * Self.topUpRatio
        case .holdIn: return end
        case .exhale: return Self.glide(from: end, to: start, p)
        case .holdOut: return start
        case .settling, .open, .focus, .closing, .overtime, .finished: return nil
        }
    }

    static func glide(from: Double, to: Double, _ p: Double) -> Double {
        from * pow(to / from, min(1, max(0, p)))
    }

    /// "196 Hz", or "1 kHz" at the top.
    static func label(_ hertz: Int) -> String {
        hertz >= 1_000 && hertz % 1_000 == 0 ? "\(hertz / 1_000) kHz" : "\(hertz) Hz"
    }
}
