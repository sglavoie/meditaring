import Foundation

/// The pitches the breath tones glide between, shared by the cyclic sigh and box breathing.
/// Breathing in glides from `start` to `end`; breathing out glides back down to `start`.
/// A hold rests where the breath left off, and the cyclic sigh's top-up sips a whole tone above `end`.
/// Persisted as "start,end", in whole hertz.
struct BreathTones: Sendable, Equatable, RawRepresentable {
    static let storageKey = "breathTones"
    static let range = 40...1_000

    /// G3, where the tones have always started.
    var start = 196
    /// D4, a fifth above, where they've always peaked.
    var end = 294

    init() {}

    init(start: Int, end: Int) {
        self.start = Self.clamped(start)
        self.end = Self.clamped(end)
    }

    init?(rawValue: String) {
        let values = rawValue.split(separator: ",").compactMap { Int($0) }
        guard values.count == 2, Self.range.contains(values[0]), Self.range.contains(values[1]) else { return nil }
        self.init(start: values[0], end: values[1])
    }

    var rawValue: String { "\(start),\(end)" }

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
        case .settling, .open, .focus, .overtime, .finished: return nil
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
