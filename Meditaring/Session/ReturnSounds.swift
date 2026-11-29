import Foundation

extension ReturnSound {
    /// The whole sound, from the strike to silence, at `sampleRate`. Rendered once per sit or
    /// preview, so the audio thread only reads it back. A vibration has none.
    func samples(sampleRate: Double) -> [Float] {
        switch self {
        case .vibration: []
        case .chime: Self.chime(sampleRate: sampleRate)
        case .bowl: MinuteBell.struckOnce(.small, seconds: seconds, peak: 0.07, sampleRate: sampleRate)
        default: recipe!.samples(sampleRate: sampleRate)
        }
    }

    /// How long it lasts, in seconds. All but the chime ring until they've faded by about 50 dB,
    /// so the fade can be followed all the way down instead of being let go partway.
    var seconds: Double {
        switch self {
        case .vibration: 0
        case .chime: Self.chimeSeconds
        case .bowl: 16
        default: recipe!.seconds
        }
    }

    private var recipe: BellRecipe? {
        switch self {
        case .chime, .bowl, .vibration:
            nil
        case .softBell:
            // A4 with its octave and a touch of E6: the chime's notes, rounder and longer.
            BellRecipe(modes: [BellMode(frequency: 440, amplitude: 1, ring: 12),
                               BellMode(frequency: 440.5, amplitude: 0.25, ring: 11),
                               BellMode(frequency: 880, amplitude: 0.3, ring: 7),
                               BellMode(frequency: 1_318.5, amplitude: 0.1, ring: 4)],
                       attack: 0.008, seconds: 10, peak: 0.058)
        case .tingsha:
            // Two cymbals tuned to E7 a few hertz apart, so the pair beats as it rings out, with
            // E6 for a little body and a faint inharmonic shimmer above.
            BellRecipe(modes: [BellMode(frequency: 2_637, amplitude: 1, ring: 22),
                               BellMode(frequency: 2_643.5, amplitude: 0.9, ring: 20),
                               BellMode(frequency: 1_318.5, amplitude: 0.15, ring: 7),
                               BellMode(frequency: 6_960, amplitude: 0.14, ring: 4),
                               BellMode(frequency: 6_975, amplitude: 0.1, ring: 3.5)],
                       attack: 0.001, seconds: 18, peak: 0.07)
        case .crystalBowl:
            // Nearly a pure tone on G5, its two halves 0.4 Hz apart for a slow swell, with a quiet
            // octave that fades first. A soft mallet, so it blooms rather than strikes.
            BellRecipe(modes: [BellMode(frequency: 784, amplitude: 1, ring: 26),
                               BellMode(frequency: 784.4, amplitude: 0.6, ring: 24),
                               BellMode(frequency: 1_568, amplitude: 0.08, ring: 9)],
                       attack: 0.06, seconds: 22, peak: 0.052)
        }
    }

    private static let chimeSeconds = 1.5

    /// The chime every return rang before there was a choice, sample for sample: A5 and E6,
    /// struck and gone. Its last moment fades to nothing, so it never ends on a click.
    private static func chime(sampleRate: Double) -> [Float] {
        let count = Int(chimeSeconds * sampleRate)
        let fadeFrom = count - Int(0.1 * sampleRate)
        return (0..<count).map { i in
            let dt = Double(i) / sampleRate
            let envelope = exp(-dt * 3.5) * min(1, dt * 200)
            var sample = 0.08 * envelope * (sin(2 * .pi * 880 * dt) + 0.5 * sin(2 * .pi * 1320 * dt))
            if i >= fadeFrom {
                let left = Double(count - i) / Double(count - fadeFrom)
                sample *= left * left
            }
            return Float(sample)
        }
    }
}

/// What a return taken back sounds like, whichever return sound is chosen: two soft notes
/// falling, E then C, the chime's two rising notes turned round. In the app's one key, and
/// quieter and shorter than any return, so undoing never rings louder than noticing did.
enum UndoSound {
    /// E5 then C5.
    static let notes: [Double] = [659.25, 523.25]
    /// When the second note falls, after the first.
    static let gap = 0.14
    static let seconds = 0.5

    /// The whole sound at `sampleRate`, rendered once per sit. Its last moment fades to nothing,
    /// so it never ends on a click.
    static func samples(sampleRate: Double) -> [Float] {
        let count = Int(seconds * sampleRate)
        let fadeFrom = count - Int(0.08 * sampleRate)
        return (0..<count).map { i in
            let t = Double(i) / sampleRate
            var sample = 0.0
            for (index, frequency) in notes.enumerated() {
                let dt = t - Double(index) * gap
                guard dt >= 0 else { continue }
                // A soft mallet: a gentle attack, a quick fall, and a faint octave for roundness.
                let envelope = exp(-dt * 9) * min(1, dt * 120)
                sample += 0.03 * envelope * (sin(2 * .pi * frequency * dt) + 0.2 * sin(4 * .pi * frequency * dt))
            }
            if i >= fadeFrom {
                let left = Double(count - i) / Double(count - fadeFrom)
                sample *= left * left
            }
            return Float(sample)
        }
    }
}
