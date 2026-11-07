import Foundation

/// One recorded breath of a set: how many seconds it was breathed for, from its name
/// ("exhale-6-2" is a 6 s exhale), and its samples, as recorded.
struct BreathTake: Sendable {
    var seconds: Int?
    var samples: [Float]

    /// Every recording at `urls`, decoded to mono at `sampleRate`, by kind.
    static func load(_ urls: [BreathSets.Kind: [URL]], sampleRate: Double) -> [BreathSets.Kind: [BreathTake]] {
        urls.mapValues { urls in
            urls.compactMap { url in
                FocusClips.decode(url, sampleRate: sampleRate).map { samples in
                    let name = url.deletingPathExtension().lastPathComponent
                    return BreathTake(seconds: BreathSets.parse(name).flatMap { BreathSets.seconds(of: $0.take) },
                                      samples: samples)
                }
            }
        }
    }
}

/// A person breathing in time with the sit's pattern, from one set's recordings. Each step plays a
/// take recorded for exactly its count, at its own pace, never sped up or slowed down: a 6 s exhale
/// plays `exhale-6`. The takes recorded for the same count take turns from one breath to the next.
/// Holds are quiet, as a held breath is. Plain samples, so the render thread only reads them.
struct BreathClips: Sendable {
    struct Step: Sendable {
        /// Each take, made exactly as long as the step by quiet after it.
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

    /// `recordings` holds one set's takes by kind, at `sampleRate`. A sit without a paced breath,
    /// or a set without an inhale and an exhale, makes `none`.
    init(plan: SessionPlan, recordings: [BreathSets.Kind: [BreathTake]], sampleRate: Double, level: Double,
         seed: UInt64 = .random(in: .min ... .max)) {
        guard let pattern = plan.pattern,
              recordings[.inhale]?.isEmpty == false, recordings[.exhale]?.isEmpty == false else { return }
        var random = SplitMix64(seed: seed)
        func step(_ phase: BreathPhase, kind: BreathSets.Kind) -> Step? {
            guard let seconds = pattern.steps.first(where: { $0.phase == phase })?.seconds else { return nil }
            let length = Int((seconds * sampleRate).rounded())
            let takes: [[Float]]
            if kind == .topUp, let sips = recordings[.topUp], !sips.isEmpty {
                // Always the same short sip, whatever the counts: every take fits.
                takes = sips.filter { !$0.samples.isEmpty }.prefix(Self.maxTakes)
                    .map { Self.fit($0.samples, to: length, sampleRate: sampleRate) }
            } else {
                // A set without a top-up lends the start of its shortest inhales: the first sip of a breath in.
                takes = Self.takes(from: recordings[kind]?.isEmpty == false ? recordings[kind]! : recordings[.inhale]!,
                                   seconds: seconds, sampleRate: sampleRate)
            }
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

    /// The takes recorded for a step of `seconds`, each made exactly as long as the step. When the
    /// set has none for that count, the nearest count it has stands in, the shorter on a tie: a
    /// breath that ends early sounds natural, one cut short less so. A take without seconds in its
    /// name counts for as long as it sounds.
    static func takes(from recordings: [BreathTake], seconds: Double, sampleRate: Double) -> [[Float]] {
        let usable = recordings.filter { !$0.samples.isEmpty }
        let length = Int((seconds * sampleRate).rounded())
        guard length > 0, !usable.isEmpty else { return [] }
        func count(_ take: BreathTake) -> Double {
            take.seconds.map(Double.init) ?? (Double(take.samples.count) / sampleRate).rounded()
        }
        let nearest = usable.map(count).min { a, b in
            let (da, db) = (abs(a - seconds), abs(b - seconds))
            return da != db ? da < db : a < b
        }!
        return usable.filter { count($0) == nearest }.prefix(maxTakes).map { fit($0.samples, to: length, sampleRate: sampleRate) }
    }

    /// Takes of one count kept per step.
    static let maxTakes = 6

    /// `take` made exactly `length` frames long, at its own pace: followed by quiet, or, when it
    /// runs past the step, cut short with a fade so it trails off rather than stops.
    static func fit(_ take: [Float], to length: Int, sampleRate: Double) -> [Float] {
        guard length > 0, !take.isEmpty else { return [] }
        var out = take
        if out.count > length {
            out.removeLast(out.count - length)
            let fade = max(1, min(length / 4, Int(0.3 * sampleRate)))
            for i in 0..<fade { out[length - fade + i] *= Float(1 - Double(i + 1) / Double(fade)) }
        } else {
            out += [Float](repeating: 0, count: length - out.count)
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
