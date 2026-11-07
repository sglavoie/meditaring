import Foundation

/// Synthesizes a background sound one sample at a time, normalized to an RMS of about 1.
/// It's a value owned by a single render thread and allocates nothing while rendering.
struct NoiseGenerator {
    let kind: BackgroundSound.Kind
    private let sampleRate: Double
    private var random = SplitMix64(seed: 0x6D65_6469_7461)
    private var phase = 0.0
    // Paul Kellet's pink filter.
    private var p0 = 0.0, p1 = 0.0, p2 = 0.0, p3 = 0.0, p4 = 0.0, p5 = 0.0, p6 = 0.0
    private var brownLevel = 0.0
    // Grey: white noise through a rough inverse of the ear's equal-loudness curve.
    private var lows: Biquad
    private var presence: Biquad
    private var highs: Biquad
    private var struck: StruckBowls?
    private var sung: SungBowl?

    /// `seed` picks the bowls' strikes and the sung bowl's drift: random by default, so no two sits
    /// play the same pattern. `firstStrike` is how many seconds in a struck bowl is first struck;
    /// a sit waits for its sound to finish swelling in, so the strike lands at full strength.
    init(kind: BackgroundSound.Kind, sampleRate: Double, seed: UInt64 = .random(in: .min ... .max),
         firstStrike: Double = 0.5) {
        self.kind = kind
        self.sampleRate = sampleRate
        func bowls(_ shapes: [BowlShape], _ gain: Double) -> StruckBowls {
            StruckBowls(shapes: shapes, gain: gain, sampleRate: sampleRate, seed: seed, firstStrike: firstStrike)
        }
        switch kind {
        case .bowl: struck = bowls([.medium], Self.bowlGain)
        case .bowlLarge: struck = bowls([.large], Self.largeBowlGain)
        case .bowlSmall: struck = bowls([.small], Self.smallBowlGain)
        case .bowlSet: struck = bowls(BowlShape.set, Self.bowlSetGain)
        case .bowlSung: sung = SungBowl(sampleRate: sampleRate, seed: seed)
        default: break
        }
        lows = .lowShelf(frequency: 250, gainDB: 18, slope: 0.5, sampleRate: sampleRate)
        presence = .peaking(frequency: 3_500, gainDB: -8, q: 0.9, sampleRate: sampleRate)
        highs = .highShelf(frequency: min(10_000, sampleRate * 0.4), gainDB: 6, slope: 0.7, sampleRate: sampleRate)
    }

    /// For struck bowls, how long they take to fall silent once no longer struck; nil for
    /// sounds that never stop by themselves and must be faded instead.
    var ringOutSeconds: Double? { struck?.ringOutSeconds }

    /// Struck bowls are struck no more, and ring on until they fade.
    mutating func fallSilent() {
        struck?.fallSilent()
    }

    mutating func next() -> Double {
        switch kind {
        case .off:
            return 0
        case .white:
            return white() * 1.732
        case .pink:
            let w = white()
            p0 = 0.99886 * p0 + w * 0.0555179
            p1 = 0.99332 * p1 + w * 0.0750759
            p2 = 0.96900 * p2 + w * 0.1538520
            p3 = 0.86650 * p3 + w * 0.3104856
            p4 = 0.55000 * p4 + w * 0.5329522
            p5 = -0.7616 * p5 - w * 0.0168980
            let pink = p0 + p1 + p2 + p3 + p4 + p5 + p6 + w * 0.5362
            p6 = w * 0.115926
            return pink * Self.pinkGain
        case .brown:
            // A leaky integral of white noise, so it never drifts off to one side.
            brownLevel = (brownLevel + 0.02 * white()) / 1.02
            return brownLevel * Self.brownGain
        case .grey:
            return highs.process(presence.process(lows.process(white()))) * Self.greyGain
        case .bowl, .bowlLarge, .bowlSmall, .bowlSet:
            return struck!.next()
        case .bowlSung:
            return sung!.next()
        case .tone60, .tone125, .tone250, .tone500, .tone1k, .tone2k, .tone4k, .tone8k:
            phase = (phase + (kind.frequency ?? 0) / sampleRate).truncatingRemainder(dividingBy: 1)
            return sin(2 * .pi * phase) * 1.414
        }
    }

    /// -1..<1, evenly spread.
    private mutating func white() -> Double {
        random.unit() * 2 - 1
    }

    // Measured over a minute of output, so each noise comes out at an RMS of about 1.
    static let pinkGain = 0.570
    static let brownGain = 17.48
    static let greyGain = 1.095
    // Measured over ten minutes and five seeds, as strikes come and go.
    static let bowlGain = 8.067
    static let largeBowlGain = 7.668
    static let smallBowlGain = 9.331
    static let bowlSetGain = 3.704
}

/// One second-order filter section, from Robert Bristow-Johnson's Audio EQ Cookbook.
struct Biquad {
    private let b0, b1, b2, a1, a2: Double
    private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

    private init(b0: Double, b1: Double, b2: Double, a0: Double, a1: Double, a2: Double) {
        self.b0 = b0 / a0
        self.b1 = b1 / a0
        self.b2 = b2 / a0
        self.a1 = a1 / a0
        self.a2 = a2 / a0
    }

    mutating func process(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1
        x1 = x
        y2 = y1
        y1 = y
        return y
    }

    static func lowShelf(frequency: Double, gainDB: Double, slope: Double, sampleRate: Double) -> Biquad {
        let (a, cosw, alpha) = shelf(frequency, gainDB, slope, sampleRate)
        let root = 2 * a.squareRoot() * alpha
        return Biquad(b0: a * ((a + 1) - (a - 1) * cosw + root),
                      b1: 2 * a * ((a - 1) - (a + 1) * cosw),
                      b2: a * ((a + 1) - (a - 1) * cosw - root),
                      a0: (a + 1) + (a - 1) * cosw + root,
                      a1: -2 * ((a - 1) + (a + 1) * cosw),
                      a2: (a + 1) + (a - 1) * cosw - root)
    }

    static func highShelf(frequency: Double, gainDB: Double, slope: Double, sampleRate: Double) -> Biquad {
        let (a, cosw, alpha) = shelf(frequency, gainDB, slope, sampleRate)
        let root = 2 * a.squareRoot() * alpha
        return Biquad(b0: a * ((a + 1) + (a - 1) * cosw + root),
                      b1: -2 * a * ((a - 1) + (a + 1) * cosw),
                      b2: a * ((a + 1) + (a - 1) * cosw - root),
                      a0: (a + 1) - (a - 1) * cosw + root,
                      a1: 2 * ((a - 1) - (a + 1) * cosw),
                      a2: (a + 1) - (a - 1) * cosw - root)
    }

    static func peaking(frequency: Double, gainDB: Double, q: Double, sampleRate: Double) -> Biquad {
        let a = pow(10, gainDB / 40)
        let w0 = 2 * .pi * frequency / sampleRate
        let alpha = sin(w0) / (2 * q)
        return Biquad(b0: 1 + alpha * a, b1: -2 * cos(w0), b2: 1 - alpha * a,
                      a0: 1 + alpha / a, a1: -2 * cos(w0), a2: 1 - alpha / a)
    }

    private static func shelf(_ frequency: Double, _ gainDB: Double, _ slope: Double,
                              _ sampleRate: Double) -> (a: Double, cosw: Double, alpha: Double) {
        let a = pow(10, gainDB / 40)
        let w0 = 2 * .pi * frequency / sampleRate
        let alpha = sin(w0) / 2 * ((a + 1 / a) * (1 / slope - 1) + 2).squareRoot()
        return (a, cos(w0), alpha)
    }
}

/// A soft "shh" whose band of breath can glide: white noise through two band-pass filters tuned
/// to the same centre, which may move every sample. At any centre it comes out at the RMS of a
/// sine wave, 1/√2, so it drops in for one. Owned by a single render thread; allocates nothing.
struct BreathShh {
    private let sampleRate: Double
    private var random = SplitMix64(seed: 0x7368_6868)
    private var first = GlidingBandPass()
    private var second = GlidingBandPass()

    /// Broad enough to sound like breath rather than a whistle, narrow enough to be heard gliding.
    static let q = 1.2

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    /// The next sample of the shh, its band centred at `centre` hertz.
    mutating func next(centre: Double) -> Double {
        let centre = min(max(20, centre), sampleRate * 0.45)
        let g = tan(.pi * centre / sampleRate)
        let k = 1 / Self.q
        let white = random.unit() * 2 - 1
        let band = second.process(first.process(white, g: g, k: k), g: g, k: k)
        // Two unity-peak band-passes in a row pass white noise's variance (1/3) over a band about
        // π·centre / (2·Q·rate) wide; scale that back up to a sine's RMS. The sine takes in the
        // narrowing a high centre gets from the filter's warping, so the level holds up to 8 kHz.
        let variance = (1.0 / 3) * sin(2 * .pi * centre / sampleRate) / (4 * Self.q)
        return band * (0.5 / variance).squareRoot()
    }
}

/// A band-pass of unity peak gain whose centre can change every sample without clicking:
/// Andrew Simper's trapezoidal state-variable filter.
private struct GlidingBandPass {
    private var ic1 = 0.0, ic2 = 0.0

    /// `g` is tan(π·centre / rate); `k` is 1/Q.
    mutating func process(_ x: Double, g: Double, k: Double) -> Double {
        let a1 = 1 / (1 + g * (g + k))
        let a2 = g * a1
        let a3 = g * a2
        let v3 = x - ic2
        let v1 = a1 * ic1 + a2 * v3
        let v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        return k * v1
    }
}
