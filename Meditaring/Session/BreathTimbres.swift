import Foundation

/// The breath tones' sounds other than the plain wave, each gliding with the breath between the
/// chosen pitches. Every one comes out at the RMS of a sine wave, 1/√2, scaled by its own level,
/// so it drops in for the wave. Owned by a single render thread; allocates nothing while rendering.
struct BreathTimbres {
    private var shh: BreathNoise
    private var hum: BreathHum
    private var flute: BreathFlute

    init(sampleRate: Double) {
        shh = BreathNoise(sampleRate: sampleRate, q: Self.shhQ, seed: 0x7368_6868)
        hum = BreathHum(sampleRate: sampleRate)
        flute = BreathFlute(sampleRate: sampleRate)
    }

    /// The next sample of `sound` at `frequency` hertz, or 0 for the wave, which the voice plays itself.
    mutating func next(_ sound: BreathTones.Sound, frequency: Double) -> Double {
        switch sound {
        case .wave: 0
        case .shh: Self.shhLevel * shh.next(centre: frequency * BreathTones.shhRatio)
        case .hum: Self.humLevel * hum.next(frequency: frequency)
        case .flute: Self.fluteLevel * flute.next(frequency: frequency)
        }
    }

    /// Broad enough to sound like breath rather than a whistle, narrow enough to be heard gliding.
    static let shhQ = 1.2

    // How loud each sound plays against the wave, at the same RMS. A sound with energy up where the
    // ear is keenest and a phone's speaker plays fully would otherwise sound far louder than the wave.
    /// About 9 dB down: the shh sits a few kilohertz up.
    static let shhLevel = 0.35
    /// About 4 dB down: the hum's harmonics reach where the wave's lone low note doesn't.
    static let humLevel = 0.6
    /// About 2 dB down: mostly the wave's own note, with a little breath and overtone around it.
    static let fluteLevel = 0.8
}

/// White noise through two band-pass filters tuned to the same centre, which may move every sample.
struct BreathNoise {
    private let sampleRate: Double
    private let q: Double
    private var random: SplitMix64
    private var first = GlidingBandPass()
    private var second = GlidingBandPass()

    init(sampleRate: Double, q: Double, seed: UInt64) {
        self.sampleRate = sampleRate
        self.q = q
        random = SplitMix64(seed: seed)
    }

    /// The next sample, its band centred at `centre` hertz.
    mutating func next(centre: Double) -> Double {
        let centre = min(max(20, centre), sampleRate * 0.45)
        let g = tan(.pi * centre / sampleRate)
        let k = 1 / q
        let white = random.unit() * 2 - 1
        let band = second.process(first.process(white, g: g, k: k), g: g, k: k)
        // Two unity-peak band-passes in a row pass white noise's variance (1/3) over a band about
        // π·centre / (2·Q·rate) wide; scale that back up to a sine's RMS. The sine takes in the
        // narrowing a high centre gets from the filter's warping, so the level holds up to 8 kHz.
        let variance = (1.0 / 3) * sin(2 * .pi * centre / sampleRate) / (4 * q)
        return band * (0.5 / variance).squareRoot()
    }
}

/// Humming with the lips closed: the pitch and a dozen harmonics, falling away steeply, lifted
/// around the nose's resonance near 270 Hz and muffled above about 900 Hz by the closed mouth.
/// A slight, slow waver keeps it sounding like a voice rather than an organ.
struct BreathHum {
    private let sampleRate: Double
    private var phase = 0.0
    private var vibrato = 0.0
    /// Each harmonic's weight, already divided by their combined weight, for `weighedAt`.
    /// Worked out again only once the pitch has moved, as the weights change slowly with it.
    private var weights: [Double]
    private var weighedAt = 0.0

    static let harmonicCount = 12

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        weights = Array(repeating: 0, count: Self.harmonicCount)
    }

    mutating func next(frequency: Double) -> Double {
        if abs(frequency - weighedAt) > weighedAt * 0.001 { weigh(frequency) }
        vibrato = (vibrato + 4.6 / sampleRate).truncatingRemainder(dividingBy: 1)
        let pitch = frequency * (1 + 0.003 * sin(2 * .pi * vibrato))
        phase = (phase + pitch / sampleRate).truncatingRemainder(dividingBy: 1)
        let theta = 2 * .pi * phase
        // sin(nθ) by recurrence: one sine and one cosine for every harmonic.
        let twoCos = 2 * cos(theta)
        var previous = 0.0, current = sin(theta), sum = 0.0
        for weight in weights {
            sum += weight * current
            (previous, current) = (current, twoCos * current - previous)
        }
        return sum
    }

    /// Each harmonic is a sine of RMS weight/√2, so dividing by their combined weight gives a sine's RMS.
    /// Harmonics too near the top of what the rate can play are left out.
    private mutating func weigh(_ frequency: Double) {
        weighedAt = frequency
        var power = 0.0
        for n in 1...Self.harmonicCount {
            let hertz = Double(n) * frequency
            let weight = hertz < sampleRate * 0.45 ? Self.weight(n: n, hertz: hertz) : 0
            weights[n - 1] = weight
            power += weight * weight
        }
        let scale = power > 0 ? 1 / power.squareRoot() : 0
        for n in weights.indices { weights[n] *= scale }
    }

    static func weight(n: Int, hertz: Double) -> Double {
        let n = Double(n)
        let rolloff = 1 / (n * n.squareRoot())
        let nasal = 1 + 2 / (1 + ((hertz - 270) / 110) * ((hertz - 270) / 110))
        let ratio = (hertz / 900) * (hertz / 900)
        let muffle = 1 / (1 + ratio * ratio)
        return rolloff * nasal * muffle
    }
}

/// A soft wooden flute: mostly the pitch itself with a little of its octave and twelfth, a gentle
/// vibrato, and a breath of noise around the note, as air across an embouchure.
struct BreathFlute {
    private let sampleRate: Double
    private var phase = 0.0
    private var vibrato = 0.0
    private var air: BreathNoise

    /// The tone's partials: the pitch, its octave and the twelfth above.
    static let partials = (1.0, 0.22, 0.08)
    /// How much breath plays with the tone, in RMS against it.
    static let breath = 0.4

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        air = BreathNoise(sampleRate: sampleRate, q: 2.5, seed: 0x666C_7574)
    }

    mutating func next(frequency: Double) -> Double {
        vibrato = (vibrato + 5.0 / sampleRate).truncatingRemainder(dividingBy: 1)
        let pitch = frequency * (1 + 0.0035 * sin(2 * .pi * vibrato))
        phase = (phase + pitch / sampleRate).truncatingRemainder(dividingBy: 1)
        let theta = 2 * .pi * phase
        let (a, b, c) = Self.partials
        let tone = (a * sin(theta) + b * sin(2 * theta) + c * sin(3 * theta)) / (a * a + b * b + c * c).squareRoot()
        // The air sits around the octave, where a flute's breath is heard most.
        let noise = air.next(centre: frequency * 2)
        return (tone + Self.breath * noise) / (1 + Self.breath * Self.breath).squareRoot()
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
