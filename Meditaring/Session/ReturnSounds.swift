import Accelerate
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

    private static let chimeSeconds = 2.4

    /// How loud the chime is over its first second, as an RMS level: the level of the two pure
    /// notes it used to be, which every other return sound is matched to.
    static let chimeLevel = 0.0236

    /// When the E is struck, after the A: one light stroke across two bars, heard as two notes.
    static let chimeStagger = 0.045

    /// Two small metal bars, A5 then E6, touched with a light mallet in one stroke. Each rings
    /// with a bar's own overtones (1 : 2.76 : 5.40, never harmonics), which fade far sooner than
    /// its note, and as a pair of modes a hertz or so apart, so it shimmers faintly as real metal
    /// does. A short tick of the mallet's contact comes with each strike. Brief, as it always was,
    /// but ringing out on its own decay rather than a pure tone's.
    private static func chime(sampleRate: Double) -> [Float] {
        let count = Int(chimeSeconds * sampleRate)
        let a = bar(880, ring: 2.6, amplitude: 1, seconds: chimeSeconds, sampleRate: sampleRate)
        let e = bar(1_318.5, ring: 2.1, amplitude: 0.5, seconds: chimeSeconds - chimeStagger, sampleRate: sampleRate)
        let offset = Int(chimeStagger * sampleRate)
        var samples = a
        for i in e.indices where offset + i < count { samples[offset + i] += e[i] }
        addTick(to: &samples, at: 0, strength: 1, sampleRate: sampleRate)
        addTick(to: &samples, at: offset, strength: 0.7, sampleRate: sampleRate)
        // Matched by loudness over the first second, not by peak, so the tick never sets the level.
        let first = samples.prefix(Int(sampleRate))
        let rms = (first.reduce(0) { $0 + Double($1) * Double($1) } / Double(first.count)).squareRoot()
        return rms > 0 ? vDSP.multiply(Float(chimeLevel / rms), samples) : samples
    }

    /// One bar struck: its note as a close pair of modes, and its two upper modes, quick to fade.
    private static func bar(_ f: Double, ring: Double, amplitude: Double, seconds: Double,
                            sampleRate: Double) -> [Float] {
        BellRecipe(modes: [BellMode(frequency: f, amplitude: 1, ring: ring),
                           BellMode(frequency: f + 1.3, amplitude: 0.28, ring: ring * 0.9),
                           BellMode(frequency: f * 2.756, amplitude: 0.2, ring: ring * 0.32),
                           BellMode(frequency: f * 5.404, amplitude: 0.07, ring: ring * 0.12)],
                   attack: 0.0015, seconds: seconds, peak: amplitude).samples(sampleRate: sampleRate)
    }

    /// The mallet meeting the bar: a few milliseconds of bright noise, differenced so only its
    /// highs are left, eased in and out so it has no edge to click on. The same every time.
    private static func addTick(to samples: inout [Float], at start: Int, strength: Double, sampleRate: Double) {
        var random = SplitMix64(seed: 0x6368_696D_65)
        let length = Int(0.012 * sampleRate)
        var last = 0.0
        for i in 0..<length where start + i < samples.count {
            let t = Double(i) / sampleRate
            let white = random.unit() * 2 - 1
            let high = white - last
            last = white
            let envelope = (1 - exp(-t / 0.0004)) * exp(-t / 0.0025)
            samples[start + i] += Float(0.05 * strength * envelope * high)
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
