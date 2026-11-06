import Foundation

/// A person breathing in time with the sit's pattern, made at the start of the sit from one
/// set's recordings. Every take is stretched or squeezed to the exact length of its step, so the
/// breath follows the meditator's own counts, and the takes take turns from one breath to the
/// next. Holds are quiet, as a held breath is. Plain samples, so the render thread only reads them.
struct BreathClips: Sendable {
    struct Step: Sendable {
        /// Each take, exactly as long as the step.
        let takes: [[Float]]
        /// Which take each breath of the sit plays, by breath.
        let order: [Int]
    }

    var inhale: Step?
    var topUp: Step?
    var exhale: Step?
    /// How loud to play them, as a multiplier on the levelled recordings.
    var level: Double = 0

    static let none = BreathClips()

    var isOn: Bool { inhale != nil || exhale != nil }

    private init() {}

    /// `recordings` holds one set's takes by kind, as mono samples at `sampleRate`. A sit without a
    /// paced breath, or a set without an inhale and an exhale, makes `none`.
    init(plan: SessionPlan, recordings: [BreathSets.Kind: [[Float]]], sampleRate: Double, level: Double,
         seed: UInt64 = .random(in: .min ... .max)) {
        guard let pattern = plan.pattern,
              recordings[.inhale]?.isEmpty == false, recordings[.exhale]?.isEmpty == false else { return }
        var random = SplitMix64(seed: seed)
        func step(_ phase: BreathPhase, kind: BreathSets.Kind) -> Step? {
            guard let seconds = pattern.steps.first(where: { $0.phase == phase })?.seconds else { return nil }
            // A set without a top-up lends the start of its inhales: the first sip of a breath in.
            let takes = Self.takes(from: recordings[kind]?.isEmpty == false ? recordings[kind]! : recordings[.inhale]!,
                                   length: Int((seconds * sampleRate).rounded()), sampleRate: sampleRate)
            guard !takes.isEmpty else { return nil }
            return Step(takes: takes, order: Self.order(takes: takes.count, breaths: plan.cycles, using: &random))
        }
        inhale = step(.inhale, kind: .inhale)
        topUp = step(.topUp, kind: .topUp)
        exhale = step(.exhale, kind: .exhale)
        self.level = level
    }

    /// The breath at `moment`, before `level`; 0 between the breaths and outside them.
    func sample(_ moment: BreathMoment) -> Double {
        let step: Step? = switch moment.phase {
        case .inhale: inhale
        case .topUp: topUp
        case .exhale: exhale
        default: nil
        }
        guard let step, !step.takes.isEmpty else { return 0 }
        let take = step.takes[step.order.isEmpty ? 0 : step.order[min(moment.cycleIndex, step.order.count - 1)]]
        let index = Int(moment.progress * Double(take.count))
        guard index >= 0, index < take.count else { return 0 }
        return level * Double(take[index])
    }

    /// The most a take is sped up or slowed down. Past this a breath starts to sound strained or
    /// smeared, so a take that would need more is cut short, or ends early and leaves a little quiet.
    static let maxStretch = 2.0
    /// Takes kept per step: the ones closest to its length.
    static let maxTakes = 4

    /// The takes that fit `length` frames best, each made exactly that long. Takes within half
    /// again of the best fit are kept too, for variety.
    static func takes(from recordings: [[Float]], length: Int, sampleRate: Double) -> [[Float]] {
        let usable = recordings.filter { !$0.isEmpty }
        guard length > 0, !usable.isEmpty else { return [] }
        func misfit(_ take: [Float]) -> Double { abs(log(Double(take.count) / Double(length))) }
        let best = usable.map(misfit).min()!
        return usable.filter { misfit($0) <= best + log(1.5) }
            .sorted { misfit($0) < misfit($1) }
            .prefix(maxTakes)
            .map { fit($0, to: length, sampleRate: sampleRate) }
    }

    /// `take` made exactly `length` frames long: stretched or squeezed by up to `maxStretch`,
    /// then cut short with a fade, or followed by quiet.
    static func fit(_ take: [Float], to length: Int, sampleRate: Double) -> [Float] {
        guard length > 0, !take.isEmpty else { return [] }
        let rate = min(maxStretch, max(1 / maxStretch, Double(take.count) / Double(length)))
        var out = abs(rate - 1) < 0.01 ? take : stretch(take, rate: rate, grain: Int(grainSeconds * sampleRate))
        if out.count > length {
            out.removeLast(out.count - length)
            // Trailing off over the last part, as a breath does, rather than stopping.
            let fade = max(1, min(length / 4, Int(0.5 * sampleRate)))
            for i in 0..<fade { out[length - fade + i] *= Float(1 - Double(i + 1) / Double(fade)) }
        } else {
            out += [Float](repeating: 0, count: length - out.count)
        }
        return out
    }

    /// Grains this long overlap to make the stretched breath: long enough to keep its texture,
    /// short enough to follow it as it swells and fades.
    static let grainSeconds = 0.06

    /// `input` played `rate` times as fast without changing its pitch, by overlapping windowed
    /// grains read from where the breath has got to. A breath is noise-like, so grains read from
    /// slightly scattered places blend without the hollow ring a regular overlap would give it.
    static func stretch(_ input: [Float], rate: Double, grain: Int) -> [Float] {
        let n = input.count
        let size = min(grain, n) & ~1
        let outCount = Int((Double(n) / rate).rounded())
        guard size >= 4, rate > 0 else { return input }
        let hop = size / 2
        // A periodic Hann window: two overlapping by half sum to exactly 1, so the level holds steady.
        let window = (0..<size).map { Float(0.5 - 0.5 * cos(2 * .pi * Double($0) / Double(size))) }
        var out = [Float](repeating: 0, count: outCount)
        var random = SplitMix64(seed: UInt64(n))
        let scatter = hop / 2
        input.withUnsafeBufferPointer { source in
            window.withUnsafeBufferPointer { w in
                out.withUnsafeMutableBufferPointer { target in
                    // Starting half a grain early, so the first frames have their full share too.
                    var o = -hop
                    while o < outCount {
                        let jitter = scatter > 0 ? Int(random.next() % UInt64(2 * scatter + 1)) - scatter : 0
                        let s = min(n - size, max(0, Int(Double(o + hop) * rate) - hop + jitter))
                        let from = max(0, -o), to = min(size, outCount - o)
                        if from < to {
                            for k in from..<to { target[o + k] += source[s + k] * w[k] }
                        }
                        o += hop
                    }
                }
            }
        }
        // Grains from different places add in power rather than amplitude, so the overlaps come out
        // a little quieter than the breath they came from: bring the whole take back to its loudness.
        let power = { (samples: [Float]) in samples.reduce(0) { $0 + Double($1 * $1) } / Double(max(1, samples.count)) }
        let made = power(out)
        if made > 0 {
            let gain = Float((power(input) / made).squareRoot())
            for i in out.indices { out[i] *= gain }
        }
        return out
    }

    /// Which of `takes` each breath plays: a fresh draw each time, never the one just played.
    static func order(takes: Int, breaths: Int, using random: inout SplitMix64) -> [Int] {
        guard takes > 1 else { return [Int](repeating: 0, count: max(0, breaths)) }
        var order: [Int] = []
        order.reserveCapacity(breaths)
        var last = Int(random.next() % UInt64(takes))
        for i in 0..<max(0, breaths) {
            if i == 0 {
                order.append(last)
                continue
            }
            var next = Int(random.next() % UInt64(takes - 1))
            if next >= last { next += 1 }
            order.append(next)
            last = next
        }
        return order
    }
}
