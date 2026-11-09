import Foundation

/// How one bowl rings: the modes it vibrates in, from the lowest up. A bowl's modes aren't
/// harmonics: the second sits near 2.7 times the first, the next near 5.1, then 8.2, so a bowl
/// never sounds like a plucked string. Every mode is really two resonances a fraction of a hertz
/// apart, because no hand-hammered bowl is perfectly round, and that pair beating against itself
/// is the slow, wavering "wah" a bowl is known for.
struct BowlShape: Sendable {
    /// The lowest mode, in hertz.
    let fundamental: Double
    /// Each mode's pitch as a multiple of the fundamental.
    let ratios: [Double]
    /// How long each mode takes to fade by 60 dB, in seconds. Low modes ring far longer.
    let ringSeconds: [Double]
    /// How strongly a soft mallet on the rim sets off each mode.
    let weights: [Double]
    /// How far apart each mode's two resonances are, in hertz: the speed of its beating.
    let beats: [Double]

    /// How long until the whole bowl has faded by 60 dB: as long as its slowest mode rings.
    var ringOutSeconds: Double { ringSeconds.max() ?? 0 }

    /// About 10 cm across: bright and quick to fade.
    static let small = BowlShape(fundamental: 588, ratios: [1, 2.69, 4.98, 7.83],
                                 ringSeconds: [18, 8, 4, 2.2], weights: [1, 0.45, 0.2, 0.09],
                                 beats: [1.05, 2.3, 3.4, 5.2])
    /// About 18 cm across, the size most often played.
    static let medium = BowlShape(fundamental: 221, ratios: [1, 2.74, 5.12, 8.13, 11.6],
                                  ringSeconds: [34, 15, 8, 4.5, 2.6], weights: [1, 0.6, 0.32, 0.17, 0.08],
                                  beats: [0.62, 1.7, 1.15, 2.9, 4.1])
    /// About 30 cm across: a low hum that rings for most of a minute.
    static let large = BowlShape(fundamental: 112, ratios: [1, 2.81, 5.33, 8.55, 12.3, 16.6],
                                 ringSeconds: [48, 22, 12, 7, 4, 2.5], weights: [1, 0.7, 0.4, 0.22, 0.12, 0.06],
                                 beats: [0.41, 1.1, 1.8, 2.4, 3.6, 5.0])
    /// The three bowls of a set, loosely a fifth apart, as real bowls are rarely tuned exactly.
    static let set = [
        BowlShape(fundamental: 147, ratios: [1, 2.79, 5.27, 8.44, 12.1],
                  ringSeconds: [42, 19, 10, 6, 3.4], weights: [1, 0.65, 0.36, 0.2, 0.1],
                  beats: [0.48, 1.3, 1.6, 2.6, 3.8]),
        medium,
        BowlShape(fundamental: 331, ratios: [1, 2.71, 5.06, 8.0],
                  ringSeconds: [26, 11, 6, 3.2], weights: [1, 0.52, 0.26, 0.12],
                  beats: [0.83, 2.0, 2.7, 4.4]),
    ]
}

/// One resonance of a bowl: a complex one-pole filter whose state turns by the mode's pitch and
/// shrinks by its decay every sample.
private struct Resonance {
    var re = 0.0, im = 0.0
    var poleRe = 0.0, poleIm = 0.0
    var decay = 0.0, turn = 0.0
    /// How strongly a soft mallet on the rim sets it off.
    var weight = 0.0
    /// How many times its shape goes up and down around the rim: 2 for the lowest mode.
    var order = 0.0
    /// The first of a mode's pair, or the second.
    var isSecond = false
    /// How much of it reaches the listener, who sits at one place around the bowl.
    var hear = 0.0
    /// What the strike under way gives it, spread over the mallet's pulse.
    var excite = 0.0
}

/// One struck bowl as a bank of resonances, two per mode. A strike is a brief, soft pulse into
/// all of them at once; each then rings and fades on its own, so strikes overlap naturally and
/// the cost never grows.
///
/// The bank is a fixed tuple walked through a pointer, not an array or SIMD vector: it allocates
/// nothing, and plain arithmetic on it stays fast in unoptimized debug builds, where vector code
/// is slow enough to stutter the audio.
struct StruckBowl {
    private var bank = (Resonance(), Resonance(), Resonance(), Resonance(), Resonance(), Resonance(),
                        Resonance(), Resonance(), Resonance(), Resonance(), Resonance(), Resonance())
    private static let capacity = 12
    private let count: Int
    private var pulseLeft = 0
    private var pulseLength = 1
    private var hushLeft = 0
    private var hushLength = 1
    private let sampleRate: Double
    let shape: BowlShape

    init(shape: BowlShape, sampleRate: Double, listener: Double) {
        self.shape = shape
        self.sampleRate = sampleRate
        let modes = min(Self.capacity / 2, shape.ratios.count)
        count = modes * 2
        withBank { bank in
            for mode in 0..<modes {
                let n = Double(mode + 2)
                for half in 0..<2 {
                    let frequency = shape.fundamental * shape.ratios[mode] + Double(half) * shape.beats[mode]
                    // The two halves fade at slightly different rates, so the beating shifts as it rings.
                    let ring = shape.ringSeconds[mode] * (half == 0 ? 1 : 0.88)
                    var r = Resonance()
                    r.decay = pow(10, -3 / (ring * sampleRate))
                    r.turn = 2 * .pi * frequency / sampleRate
                    r.poleRe = r.decay * cos(r.turn)
                    r.poleIm = r.decay * sin(r.turn)
                    r.weight = shape.weights[mode]
                    r.order = n
                    r.isSecond = half == 1
                    // The room carries some of both halves to every listener, so neither ever vanishes.
                    let facing = half == 0 ? cos(n * listener) : sin(n * listener)
                    r.hear = 0.4 + 0.6 * abs(facing)
                    bank[mode * 2 + half] = r
                }
            }
        }
    }

    private mutating func withBank<R>(_ body: (UnsafeMutablePointer<Resonance>) -> R) -> R {
        withUnsafeMutablePointer(to: &bank) { tuple in
            body(UnsafeMutableRawPointer(tuple).assumingMemoryBound(to: Resonance.self))
        }
    }

    /// Where the mallet lands sets how the two halves of each mode share the energy, and so how
    /// deeply that mode beats. A harder mallet is a shorter pulse. A strike while the bowl is being
    /// hushed calls the hush off: what's left is far too faint to matter, and the new ringing must last.
    mutating func strike(strength: Double, angle: Double, hardness: Double) {
        hushLeft = 0
        setExcitation(strength: strength, angle: angle)
        pulseLength = max(1, Int(hardness * sampleRate))
        pulseLeft = pulseLength
    }

    /// Fades what's left of the ringing to true silence over `seconds`, then stills the bowl.
    mutating func hush(seconds: Double) {
        hushLength = max(1, Int(seconds * sampleRate))
        hushLeft = hushLength
    }

    /// Adds a strike that landed `secondsAgo`, already partly faded, so a bowl can be heard ringing
    /// from the first sample instead of starting in silence.
    mutating func ring(strength: Double, angle: Double, secondsAgo: Double) {
        setExcitation(strength: strength, angle: angle)
        let frames = secondsAgo * sampleRate
        let count = count
        withBank { bank in
            for i in 0..<count {
                let size = bank[i].excite * pow(bank[i].decay, frames)
                let angle = (bank[i].turn * frames).truncatingRemainder(dividingBy: 2 * .pi)
                bank[i].re += size * cos(angle)
                bank[i].im += size * sin(angle)
                bank[i].excite = 0
            }
        }
    }

    private mutating func setExcitation(strength: Double, angle: Double) {
        let count = count
        withBank { bank in
            for i in 0..<count {
                let along = bank[i].order * angle
                bank[i].excite = bank[i].weight * strength * (bank[i].isSecond ? sin(along) : cos(along))
            }
        }
    }

    mutating func next() -> Double {
        var input = 0.0
        if pulseLeft > 0 {
            // A raised-cosine pulse that sums to 1: rounded like felt, not a click.
            let k = Double(pulseLength - pulseLeft) + 0.5
            pulseLeft -= 1
            input = (1 - cos(2 * .pi * k / Double(pulseLength))) / Double(pulseLength)
        }
        let count = count
        var sample = withBank { bank in
            var sample = 0.0
            var i = 0
            while i < count {
                let r = bank + i
                let re = r.pointee.re, im = r.pointee.im
                let poleRe = r.pointee.poleRe, poleIm = r.pointee.poleIm
                r.pointee.re = poleRe * re - poleIm * im + r.pointee.excite * input
                let newIm = poleRe * im + poleIm * re
                r.pointee.im = newIm
                sample += r.pointee.hear * newIm
                i += 1
            }
            return sample
        }
        if hushLeft > 0 {
            let fade = Double(hushLeft) / Double(hushLength)
            sample *= fade * fade
            hushLeft -= 1
            if hushLeft == 0 { still() }
        }
        return sample
    }

    private mutating func still() {
        let count = count
        withBank { bank in
            for i in 0..<count {
                bank[i].re = 0
                bank[i].im = 0
            }
        }
    }
}

/// One to three bowls struck by a soft mallet. A bowl played alone rings until it has faded
/// to silence before it's struck again, so the sound can be followed all the way out. A set is
/// struck in turn, every few seconds, never quite in rhythm, so the bowls ring over each other.
/// Normalized to an RMS of about 1 over a long sit.
struct StruckBowls {
    private var first: StruckBowl
    private var second: StruckBowl?
    private var third: StruckBowl?
    private var random: SplitMix64
    private var framesToStrike: Int
    /// For a bowl alone: when what's left of its ringing fades to silence. Negative while it isn't due.
    private var framesToHush = -1
    /// False once the bowls have been left to fall silent for good.
    private var striking = true
    private var lastStruck = 0
    private let sampleRate: Double
    private let gain: Double
    // The faint touch of the mallet on the rim, under the ringing.
    private var touchLeft = 0
    private var touchLevel = 0.0
    private var touchSmooth = 0.0
    private let touchFrames: Int
    private let touchLowPass: Double

    /// How long the last of a lone bowl's ringing takes to fade to nothing, once it's 60 dB down.
    static let hushSeconds = 1.0
    /// The silence after a lone bowl has rung out, before it's struck again.
    static let rest = 1.0...3.0
    /// The seconds between strikes in a set.
    static let setGap = 5.0...10.0

    /// `firstStrike` is in seconds: a lone bowl is silent until then, and a set already rings.
    init(shapes: [BowlShape], gain: Double, sampleRate: Double, seed: UInt64, firstStrike: Double) {
        self.sampleRate = sampleRate
        self.gain = gain
        ringOutSeconds = (shapes.map(\.ringOutSeconds).max() ?? 0) + Self.hushSeconds
        random = SplitMix64(seed: seed)
        first = StruckBowl(shape: shapes[0], sampleRate: sampleRate, listener: 0.37)
        second = shapes.count > 1 ? StruckBowl(shape: shapes[1], sampleRate: sampleRate, listener: 1.21) : nil
        third = shapes.count > 2 ? StruckBowl(shape: shapes[2], sampleRate: sampleRate, listener: 2.03) : nil
        touchFrames = Int(0.012 * sampleRate)
        touchLowPass = 1 - exp(-2 * .pi * 2_400 / sampleRate)
        if shapes.count > 1 {
            // Already ringing from strikes a little while ago, so a set swells in on living bowls.
            first.ring(strength: 0.85, angle: random.unit() * 2 * .pi, secondsAgo: 0.2 * shapes[0].ringSeconds[0])
            if let shape = shapes.last, shapes.count > 2 {
                third?.ring(strength: 0.7, angle: random.unit() * 2 * .pi, secondsAgo: 0.35 * shape.ringSeconds[0])
                lastStruck = 2
            }
        }
        framesToStrike = max(1, Int(firstStrike * sampleRate))
    }

    /// How long the bowls take to fall silent once they're no longer struck, at most.
    let ringOutSeconds: Double

    /// Strikes no more: whatever is ringing rings on until it fades, then hushes to silence.
    mutating func fallSilent() {
        guard striking else { return }
        striking = false
        // A lone bowl that's ringing already has its hush due, and a resting one is silent.
        // A set's bowls all ring on, so hush them once even the longest has rung out.
        if second != nil {
            framesToHush = Int((ringOutSeconds - Self.hushSeconds) * sampleRate)
        }
    }

    mutating func next() -> Double {
        if striking {
            if framesToStrike == 0 { strikeNext() }
            framesToStrike -= 1
        }
        if framesToHush == 0 {
            first.hush(seconds: Self.hushSeconds)
            second?.hush(seconds: Self.hushSeconds)
            third?.hush(seconds: Self.hushSeconds)
        }
        if framesToHush >= 0 { framesToHush -= 1 }
        var sample = first.next()
        if second != nil { sample += second!.next() }
        if third != nil { sample += third!.next() }
        if touchLeft > 0 {
            let fade = Double(touchLeft) / Double(touchFrames)
            touchLeft -= 1
            touchSmooth += touchLowPass * ((random.unit() * 2 - 1) - touchSmooth)
            sample += touchLevel * fade * fade * touchSmooth
        }
        return sample * gain
    }

    private mutating func strikeNext() {
        let count = second == nil ? 1 : third == nil ? 2 : 3
        // Any bowl but the one just struck.
        var bowl = 0
        if count > 1 {
            bowl = (lastStruck + 1 + random.int(in: 0...(count - 2))) % count
        }
        lastStruck = bowl
        // Mostly gentle, now and then softer still.
        let strength = 0.55 + 0.45 * random.unit()
        let angle = random.unit() * 2 * .pi
        let hardness = 0.0003 + 0.0003 * random.unit()
        let shape: BowlShape
        switch bowl {
        case 0:
            first.strike(strength: strength, angle: angle, hardness: hardness)
            shape = first.shape
        case 1:
            second!.strike(strength: strength, angle: angle, hardness: hardness)
            shape = second!.shape
        default:
            third!.strike(strength: strength, angle: angle, hardness: hardness)
            shape = third!.shape
        }
        touchLeft = touchFrames
        touchLevel = 0.06 * strength
        if count == 1 {
            let ringOut = shape.ringOutSeconds
            framesToHush = Int(ringOut * sampleRate)
            framesToStrike = Int((ringOut + Self.hushSeconds + pick(Self.rest)) * sampleRate)
        } else {
            framesToStrike = max(1, Int(pick(Self.setGap) * sampleRate))
        }
    }

    private mutating func pick(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * random.unit()
    }
}

/// A bowl sung by circling its rim with a wooden stick. The stick catches and slips on the
/// metal, holding the lowest mode ringing for as long as it keeps moving, with faint harmonics
/// of it from the catching. The ringing shape follows the stick around the rim, so a listener
/// in one place hears it swell and dip a few times each turn. The hand's pressure and pace drift
/// slowly, as a person's do. Normalized to an RMS of about 1.
struct SungBowl {
    private let sampleRate: Double
    private var random: SplitMix64
    // The sung mode, its harmonics from the stick, and the next mode up, faint, as a pair.
    // Plain values rather than a vector, so unoptimized debug builds keep up.
    private var phase = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    private let step: (Double, Double, Double, Double, Double, Double)
    /// Turns of the stick around the rim, and how many per second.
    private var turns = 0.0
    private var pace = 0.42
    private var paceTarget = 0.42
    private var pressure = 0.9
    private var pressureTarget = 0.9
    private var framesToDrift = 0
    private let smoothing: Double
    private var hissLow = 0.0
    private var hissBand = 0.0
    private let hissLowPass: Double
    private let hissHighPass: Double

    init(shape: BowlShape = .medium, sampleRate: Double, seed: UInt64) {
        self.sampleRate = sampleRate
        random = SplitMix64(seed: seed)
        let f = shape.fundamental
        let second = f * shape.ratios[1]
        step = (f / sampleRate, 2 * f / sampleRate, 3 * f / sampleRate, 4 * f / sampleRate,
                second / sampleRate, (second + shape.beats[1]) / sampleRate)
        smoothing = 1 - exp(-1 / (2.5 * sampleRate))
        hissLowPass = 1 - exp(-2 * .pi * 3_200 / sampleRate)
        hissHighPass = 1 - exp(-2 * .pi * 900 / sampleRate)
        turns = random.unit()
        phase = (random.unit(), random.unit(), random.unit(), random.unit(), random.unit(), random.unit())
    }

    mutating func next() -> Double {
        if framesToDrift == 0 {
            pressureTarget = 0.72 + 0.28 * random.unit()
            paceTarget = 0.36 + 0.14 * random.unit()
            framesToDrift = Int((5 + 7 * random.unit()) * sampleRate)
        }
        framesToDrift -= 1
        pressure += smoothing * (pressureTarget - pressure)
        pace += smoothing * 0.6 * (paceTarget - pace)
        turns += pace / sampleRate
        if turns >= 1 { turns -= 1 }
        phase.0 = Self.advance(phase.0, step.0)
        phase.1 = Self.advance(phase.1, step.1)
        phase.2 = Self.advance(phase.2, step.2)
        phase.3 = Self.advance(phase.3, step.3)
        phase.4 = Self.advance(phase.4, step.4)
        phase.5 = Self.advance(phase.5, step.5)

        // The lowest mode has four loudest points around the rim, so it swells four times a turn.
        let around = 2 * .pi * turns
        let swell = 1 - 0.42 * (1 - cos(4 * around)) / 2
        let harmonicSwell = 1 - 0.3 * (1 - cos(4 * around + 1.1)) / 2
        let p = pressure
        var sample = p * swell * sin(2 * .pi * phase.0)
        // Pressing harder makes the stick catch harder, which brings out more of the harmonics.
        sample += harmonicSwell * (0.16 * p * p * sin(2 * .pi * phase.1)
                                   + 0.07 * p * p * p * sin(2 * .pi * phase.2)
                                   + 0.03 * p * p * p * p * sin(2 * .pi * phase.3))
        sample += 0.06 * p * (sin(2 * .pi * phase.4) + 0.8 * sin(2 * .pi * phase.5))

        // The wood on the metal: a soft hiss that thickens as the stick passes.
        let white = random.unit() * 2 - 1
        hissLow += hissLowPass * (white - hissLow)
        hissBand += hissHighPass * (hissLow - hissBand)
        sample += 0.035 * p * (0.7 + 0.3 * cos(around)) * (hissLow - hissBand)
        return sample * Self.gain
    }

    private static func advance(_ phase: Double, _ step: Double) -> Double {
        let next = phase + step
        return next >= 1 ? next - 1 : next
    }

    /// Measured over ten minutes and five seeds.
    static let gain = 2.002
}
