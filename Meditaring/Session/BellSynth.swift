import Accelerate
import Foundation

/// One vibration of a struck instrument: a pitch that fades at its own rate. A `bloom` lets it
/// swell up after the strike instead of sounding at once, as a gong's upper shimmer does.
struct BellMode {
    var frequency: Double
    var amplitude: Double
    /// Seconds to fade by 60 dB.
    var ring: Double
    /// Seconds for the swell after the strike to reach about two thirds of its height. 0 sounds at once.
    var bloom = 0.0
}

/// How a struck bell is made: its modes, how sharply it's struck, how long it lasts and how loud it peaks.
/// The minute bells and the return sounds are built from these.
struct BellRecipe {
    var modes: [BellMode]
    /// How long the strike takes to reach full strength, in seconds: short for metal on metal,
    /// longer for a soft mallet.
    var attack: Double
    var seconds: Double
    /// Every bell peaks well under the closing bell (near 0.16), so a minute never sounds like the end.
    var peak: Double

    /// The whole bell, from the strike to silence.
    func samples(sampleRate: Double) -> [Float] {
        MinuteBell.render(self, sampleRate: sampleRate)
    }
}

extension MinuteBell {
    /// The whole bell, from the strike to silence, at `sampleRate`. Rendered once per sit or preview,
    /// so the audio thread only reads it back.
    func samples(sampleRate: Double) -> [Float] {
        recipe.map { Self.render($0, sampleRate: sampleRate) } ?? Self.bowl(sampleRate: sampleRate)
    }

    /// How long the bell lasts, in seconds.
    var seconds: Double {
        recipe?.seconds ?? Self.bowlSeconds
    }

    /// Nil for the bowl, which is struck rather than built from modes.
    private var recipe: BellRecipe? {
        switch self {
        case .softBell:
            // The bell every minute rang before there was a choice: G4 with two quiet harmonics.
            BellRecipe(modes: [BellMode(frequency: 392, amplitude: 1, ring: 4.9),
                               BellMode(frequency: 784, amplitude: 0.3, ring: 4.9),
                               BellMode(frequency: 1176, amplitude: 0.1, ring: 4.9)],
                       attack: 0.04, seconds: 4.5, peak: 0.06)
        case .chime:
            // A metal tube's modes fall at the ratios of a free bar, 1 : 2.76 : 5.40, never harmonics.
            BellRecipe(modes: [BellMode(frequency: 880, amplitude: 1, ring: 5.5),
                               BellMode(frequency: 880.7, amplitude: 0.35, ring: 5),
                               BellMode(frequency: 880 * 2.756, amplitude: 0.32, ring: 2.2),
                               BellMode(frequency: 880 * 5.404, amplitude: 0.1, ring: 0.8)],
                       attack: 0.002, seconds: 6, peak: 0.075)
        case .tingsha:
            // Two cymbals tuned a few hertz apart, so the pair beats as it rings. A thin, high
            // sound has little body for its peak, so it peaks higher to sound as present as the others.
            BellRecipe(modes: [BellMode(frequency: 2_210, amplitude: 1, ring: 8),
                               BellMode(frequency: 2_216.5, amplitude: 0.9, ring: 7.4),
                               BellMode(frequency: 1_190, amplitude: 0.12, ring: 3),
                               BellMode(frequency: 5_870, amplitude: 0.18, ring: 2.2),
                               BellMode(frequency: 5_884, amplitude: 0.14, ring: 2)],
                       attack: 0.001, seconds: 8, peak: 0.065)
        case .templeBell:
            // A cast bell's partials around A3: the hum an octave down, the prime, a minor third,
            // a fifth, the nominal an octave up and the superquint. The low ones ring longest and
            // beat slowly, which gives a large bell its hum.
            BellRecipe(modes: [BellMode(frequency: 110, amplitude: 0.7, ring: 10),
                               BellMode(frequency: 110.6, amplitude: 0.35, ring: 9),
                               BellMode(frequency: 220, amplitude: 0.5, ring: 7.5),
                               BellMode(frequency: 221.1, amplitude: 0.2, ring: 7),
                               BellMode(frequency: 261.6, amplitude: 0.4, ring: 5),
                               BellMode(frequency: 330, amplitude: 0.22, ring: 4),
                               BellMode(frequency: 440, amplitude: 0.6, ring: 3.2),
                               BellMode(frequency: 660, amplitude: 0.18, ring: 1.6),
                               BellMode(frequency: 905, amplitude: 0.08, ring: 0.9)],
                       attack: 0.004, seconds: 10, peak: 0.075)
        case .gong:
            // Crowded, inharmonic modes. The low ones sound at the strike; the upper ones swell
            // up after it and fade sooner, the shimmer a gong is known for.
            BellRecipe(modes: [BellMode(frequency: 92, amplitude: 1, ring: 10),
                               BellMode(frequency: 92.5, amplitude: 0.5, ring: 9),
                               BellMode(frequency: 138, amplitude: 0.55, ring: 8.5),
                               BellMode(frequency: 181, amplitude: 0.45, ring: 7, bloom: 0.15),
                               BellMode(frequency: 229, amplitude: 0.4, ring: 6.5, bloom: 0.3),
                               BellMode(frequency: 287, amplitude: 0.35, ring: 6, bloom: 0.45),
                               BellMode(frequency: 344, amplitude: 0.3, ring: 5.5, bloom: 0.6),
                               BellMode(frequency: 413, amplitude: 0.28, ring: 5, bloom: 0.8),
                               BellMode(frequency: 491, amplitude: 0.22, ring: 4.5, bloom: 1),
                               BellMode(frequency: 566, amplitude: 0.18, ring: 4, bloom: 1.2),
                               BellMode(frequency: 674, amplitude: 0.14, ring: 3.5, bloom: 1.4),
                               BellMode(frequency: 793, amplitude: 0.1, ring: 3, bloom: 1.6)],
                       attack: 0.025, seconds: 10, peak: 0.07)
        case .bowl:
            nil
        }
    }

    /// A bowl rings far longer than a minute bell may last, so it's let go gently partway through.
    private static let bowlSeconds = 10.0

    /// The small background bowl, struck once at a fixed spot so it sounds the same every minute.
    private static func bowl(sampleRate: Double) -> [Float] {
        struckOnce(.small, seconds: bowlSeconds, peak: 0.065, sampleRate: sampleRate)
    }

    /// `shape` struck once at a fixed spot and let go gently over its last 3 s, peaking at `peak`.
    static func struckOnce(_ shape: BowlShape, seconds: Double, peak: Double, sampleRate: Double) -> [Float] {
        var bowl = StruckBowl(shape: shape, sampleRate: sampleRate, listener: 0.37)
        bowl.strike(strength: 1, angle: 0.6, hardness: 0.0004)
        let count = Int(seconds * sampleRate)
        let fadeFrom = Int((seconds - 3) * sampleRate)
        var samples = [Float](repeating: 0, count: count)
        for i in 0..<count {
            var sample = bowl.next()
            if i >= fadeFrom {
                let left = Double(count - i) / Double(count - fadeFrom)
                sample *= left * left
            }
            samples[i] = Float(sample)
        }
        return normalized(samples, peak: peak)
    }

    /// Built with Accelerate, which runs at full speed even in debug builds, where a plain
    /// per-sample loop over a dozen modes would hold up the start of a sit by most of a second.
    static func render(_ recipe: BellRecipe, sampleRate: Double) -> [Float] {
        let count = Int(recipe.seconds * sampleRate)
        let n = vDSP.ramp(withInitialValue: 0.0, increment: 1, count: count)
        var samples = [Double](repeating: 0, count: count)
        for mode in recipe.modes {
            // amplitude · e^(-n/τ) · sin(ωn): a decaying sine, fading by 60 dB over `ring`.
            let tone = vForce.sin(vDSP.multiply(2 * .pi * mode.frequency / sampleRate, n))
            let fade = vForce.exp(vDSP.multiply(-3 * log(10) / (mode.ring * sampleRate), n))
            var voice = vDSP.multiply(mode.amplitude, vDSP.multiply(tone, fade))
            if mode.bloom > 0 {
                // Swells as 1 - e^(-n/bloom).
                let unbloomed = vForce.exp(vDSP.multiply(-1 / (mode.bloom * sampleRate), n))
                voice = vDSP.multiply(voice, vDSP.add(1, vDSP.negative(unbloomed)))
            }
            vDSP.add(samples, voice, result: &samples)
        }
        // The strike rises over `attack`.
        let attack = vDSP.clip(vDSP.multiply(1 / max(1, recipe.attack * sampleRate), n), to: 0...1)
        vDSP.multiply(samples, attack, result: &samples)
        // The last stretch fades to nothing, so cutting the bell off never clicks.
        let fadeFrames = min(count, Int(0.4 * sampleRate))
        for i in (count - fadeFrames)..<count {
            let x = Double(count - i) / Double(fadeFrames)
            samples[i] *= x * x
        }
        return normalized(vDSP.doubleToFloat(samples), peak: recipe.peak)
    }

    static func normalized(_ samples: [Float], peak: Double) -> [Float] {
        let loudest = vDSP.maximumMagnitude(samples)
        guard loudest > 0 else { return samples }
        return vDSP.multiply(Float(peak) / loudest, samples)
    }
}
