import Accelerate
import Foundation

/// The soft bell that marks each counted breath in Natural breath. Its pitch climbs from one to
/// ten, so with eyes closed the bell alone says where the count is: low near the start, high near
/// the end, and back down to the lowest at one. The same bells mark each move in Body scan and
/// Loving-kindness, rising from the first part or person to the last.
///
/// Made sample by sample from three decaying partials, as the focus cue is, rather than rendered
/// ahead: it's cheap, and each count can ring for as long as its pace allows.
enum CountBell {
    /// G3 up to E5 through C major's pentatonic scale: every pitch in C, as every sound is, with no
    /// half steps between neighbours to rub, and the top well short of shrill.
    static let frequencies: [Double] = [196.00, 220.00, 261.63, 293.66, 329.63,
                                        392.00, 440.00, 523.25, 587.33, 659.26]

    /// The pitch of the count `number`, 1 to `BreathCounting.length`.
    static func frequency(_ number: Int) -> Double {
        frequencies[min(frequencies.count, max(1, number)) - 1]
    }

    /// How long each bell rings, by 60 dB, for a count every `pace` seconds: about until the
    /// next one and a bit beyond, so neighbours overlap softly without piling up. These bells mark
    /// a pace rather than being followed to silence, so they ring shorter than the struck sounds.
    static func ringSeconds(pace: Double) -> Double {
        min(maximumRing, max(minimumRing, pace * 1.2))
    }

    static let minimumRing = 3.5
    static let maximumRing = 9.0

    /// The loudest a bell gets, well under the minute bells (near 0.06) and the closing bell, since
    /// it rings at every breath.
    static let peak = 0.034

    /// The bell for `number`, `dt` seconds after its strike, ringing for `ring` seconds, as loud as `peak`.
    static func sample(number: Int, dt: Double, ring: Double, peak: Double = peak) -> Double {
        guard dt >= 0, dt < ring else { return 0 }
        let f = frequency(number)
        // A soft mallet: the strike takes a few milliseconds to reach full strength.
        let attack = min(1, dt / 0.006)
        // Each partial fades by 60 dB over its own share of the ring: upper ones die first.
        let decay = 3 * log(10) / ring
        let body = sin(2 * .pi * f * dt) * exp(-dt * decay)
            + 0.28 * sin(2 * .pi * 2 * f * dt) * exp(-dt * decay * 1.8)
            + 0.08 * sin(2 * .pi * 3 * f * dt) * exp(-dt * decay * 3.5)
        // The ear hears a low pitch as quieter, so the low counts are a little louder to match.
        return peak / 1.36 * loudness(number) * attack * body
    }

    /// 1.15 for the lowest count down to 0.85 for the highest.
    static func loudness(_ number: Int) -> Double {
        let share = Double(min(frequencies.count, max(1, number)) - 1) / Double(frequencies.count - 1)
        return 1.15 - 0.3 * share
    }

    /// One count's bell as a sit rings it at `pace`, for previewing that pace in settings: the bell
    /// for `number`, with the rest of the previous count's bell still sounding under it: one struck
    /// `since` seconds before at its own `pace`. Each plays as the next count begins, in the last one's place.
    static func strike(number: Int, pace: Double, previous: (number: Int, pace: Double, since: Double)? = nil,
                       sampleRate: Double) -> [Float] {
        let ring = ringSeconds(pace: pace)
        var samples = render(number: number, ring: ring, from: 0, frames: Int(ring * sampleRate), sampleRate: sampleRate)
        if let previous {
            let previousRing = ringSeconds(pace: previous.pace)
            let left = Int((previousRing - previous.since) * sampleRate)
            if left > 0 {
                let tail = render(number: previous.number, ring: previousRing, from: previous.since,
                                  frames: min(left, samples.count), sampleRate: sampleRate)
                for i in tail.indices { samples[i] += tail[i] }
            }
        }
        return vDSP.doubleToFloat(samples)
    }

    /// `frames` of the bell for `number` from `start` seconds after its strike: the same sum as
    /// `sample`, built with Accelerate so a debug build doesn't hold up a tap in settings.
    private static func render(number: Int, ring: Double, from start: Double, frames: Int,
                               peak: Double = peak, sampleRate: Double) -> [Double] {
        guard frames > 0 else { return [] }
        let dt = vDSP.add(start, vDSP.multiply(1 / sampleRate, vDSP.ramp(withInitialValue: 0.0, increment: 1, count: frames)))
        let decay = 3 * log(10) / ring
        let f = frequency(number)
        var bell = [Double](repeating: 0, count: frames)
        for (multiple, amplitude, fade) in [(1.0, 1.0, 1.0), (2, 0.28, 1.8), (3, 0.08, 3.5)] {
            let tone = vForce.sin(vDSP.multiply(2 * .pi * f * multiple, dt))
            let envelope = vForce.exp(vDSP.multiply(-decay * fade, dt))
            bell = vDSP.add(bell, vDSP.multiply(amplitude, vDSP.multiply(tone, envelope)))
        }
        let attack = vDSP.clip(vDSP.multiply(1 / 0.006, dt), to: 0...1)
        return vDSP.multiply(peak / 1.36 * loudness(number), vDSP.multiply(bell, attack))
    }

    // MARK: Focus bells

    /// How long a focus bell rings, by 60 dB. A move to the next part or person comes far less often
    /// than a breath, so its bell rings longer, long enough to follow as attention settles there.
    static let focusRing = 12.0

    /// Louder than a count's bell, as loud as the soft tone it can stand in for, since it rings
    /// only at each move, but still well under the closing bell.
    static let focusPeak = 0.05

    /// The count bell whose pitch marks focus `index` of `count`, 1 to 10: the first is the lowest,
    /// the last the highest, and those between are spread over the ten pitches in between, so a
    /// short sequence still rises through the whole range. Ten focuses ring the ten counts in turn.
    static func focusNumber(index: Int, of count: Int) -> Int {
        guard count > 1 else { return frequencies.count / 2 }
        let step = Double(min(count - 1, max(0, index))) * Double(frequencies.count - 1) / Double(count - 1)
        return Int(step.rounded()) + 1
    }

    /// Focus `index` of `count`'s bell, `dt` seconds after its strike.
    static func focusSample(index: Int, of count: Int, dt: Double) -> Double {
        sample(number: focusNumber(index: index, of: count), dt: dt, ring: focusRing, peak: focusPeak)
    }

    /// Focus `index` of `count`'s bell, whole, for hearing it in settings before a sit.
    static func focusStrike(index: Int, of count: Int, sampleRate: Double) -> [Float] {
        vDSP.doubleToFloat(render(number: focusNumber(index: index, of: count), ring: focusRing, from: 0,
                                  frames: Int(focusRing * sampleRate), peak: focusPeak, sampleRate: sampleRate))
    }

    /// Every focus bell of `count`, in order, `spacing` seconds apart, each ringing on under the next:
    /// the whole sequence in a few seconds, to hear how it rises.
    /// `falling` plays them from the last to the first, as a scan from the head down rings them.
    static func focusSequence(count: Int, falling: Bool = false, spacing: Double = 1.4, sampleRate: Double) -> [Float] {
        let order = falling ? Array((0..<count).reversed()) : Array(0..<count)
        return focusSequence(bells: order.map { ($0, count) }, spacing: spacing, sampleRate: sampleRate)
    }

    /// The bells given, each as its place among so many, in order, `spacing` seconds apart.
    static func focusSequence(bells: [(index: Int, of: Int)], spacing: Double = 1.4, sampleRate: Double) -> [Float] {
        guard !bells.isEmpty else { return [] }
        let step = Int(spacing * sampleRate)
        let ring = Int(focusRing * sampleRate)
        var mix = [Double](repeating: 0, count: step * (bells.count - 1) + ring)
        for (n, bell) in bells.enumerated() {
            let samples = render(number: focusNumber(index: bell.index, of: bell.of), ring: focusRing, from: 0,
                                 frames: ring, peak: focusPeak, sampleRate: sampleRate)
            let offset = n * step
            for i in samples.indices { mix[offset + i] += samples[i] }
        }
        return vDSP.doubleToFloat(mix)
    }

    /// A sweeping scan's turns, as a sit rings them: high at the head, low at the feet, then the
    /// one between, for the whole body.
    static func sweepTurns(sampleRate: Double) -> [Float] {
        focusSequence(bells: [(2, 3), (0, 3), (1, 3)], spacing: 2, sampleRate: sampleRate)
    }
}
