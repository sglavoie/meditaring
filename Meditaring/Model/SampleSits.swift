#if DEBUG
import Foundation
import SwiftData

/// Years of believable practice, for stress-testing the trees: `just device-dev` and `just sim-dev`.
///
/// Only the dev variant (its own bundle ID and store) sets `MeditaringSampleDays` in its
/// Info.plist, so real sits are never touched. It seeds once, into an empty store.
enum SampleSits {
    static var configuredDays: Int? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "MeditaringSampleDays") as? String
        return raw.flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
    }

    /// Runs off the main thread; `@Query` picks the sits up once they're saved.
    static func seedIfConfigured(_ container: ModelContainer) {
        guard let days = configuredDays else { return }
        Task.detached(priority: .userInitiated) {
            let context = ModelContext(container)
            guard (try? context.fetchCount(FetchDescriptor<Sit>())) == 0 else { return }
            for sit in history(days: days, until: .now) {
                context.insert(sit)
            }
            try? context.save()
        }
    }

    /// Deterministic, so every install grows the same tree.
    static func history(days: Int, until end: Date, seed: UInt64 = 42) -> [Sit] {
        var rng = SplitMix64(seed: seed)
        let calendar = Calendar.current
        let firstDay = calendar.startOfDay(for: end.addingTimeInterval(-Double(days) * 86_400))
        var sits: [Sit] = []
        var breakLeft = 0

        for d in 0..<days {
            let experience = Double(d) / Double(max(1, days - 1)) // 0 at the start, 1 today
            if breakLeft > 0 {
                breakLeft -= 1
                continue
            }
            // Holidays, illness, a busy month: a break of 3 to 40 days, about three a year.
            if rng.chance(1.0 / 120) {
                breakLeft = rng.int(in: 3...40)
                continue
            }
            // The habit firms up over the years.
            guard rng.chance(0.5 + 0.35 * experience) else { continue }
            let sitsToday = rng.chance(0.04) ? 3 : rng.chance(0.2) ? 2 : 1
            guard let day = calendar.date(byAdding: .day, value: d, to: firstDay) else { continue }

            for n in 0..<sitsToday {
                let hour = n == 0 ? rng.int(in: 6...8) : rng.int(in: 18...22)
                let start = day.addingTimeInterval(Double(hour) * 3_600 + Double(rng.int(in: 0...3_599)))
                sits.append(sit(at: start, experience: experience, rng: &rng))
            }
        }
        return sits
    }

    private static func sit(at start: Date, experience: Double, rng: inout SplitMix64) -> Sit {
        let mode = mode(experience: experience, rng: &rng)
        // Sits lengthen with practice.
        let lengths = experience < 0.3 ? [3, 5, 5, 10] : experience < 0.7 ? [5, 10, 10, 15, 20] : [10, 15, 20, 20, 30]
        let planned = Double(lengths[rng.int(in: 0...(lengths.count - 1))]) * 60
        let completed = rng.chance(0.9)
        let seconds = completed ? planned : planned * (0.4 + 0.55 * rng.unit())
        let timings = ["4,4,4,4", "4,4,4,4", "4,4,4,4", "4,7,8,0", "5,5,5,5"]

        let sit = Sit(startedAt: start, plannedSeconds: planned, mode: mode,
                      timing: mode == .box ? timings[rng.int(in: 0...(timings.count - 1))] : nil)
        sit.sitSeconds = seconds
        sit.completed = completed
        // Drifting gets noticed less often as the mind steadies: 0.6 a minute early on, 0.2 later.
        let returns = Int((seconds / 60 * (0.6 - 0.4 * experience) * (0.5 + rng.unit())).rounded())
        sit.catchOffsets = (0..<returns).map { _ in seconds * rng.unit() }.sorted()
        return sit
    }

    /// Starts with natural breath, picks up the cyclic sigh, then box breathing.
    private static func mode(experience: Double, rng: inout SplitMix64) -> SessionMode {
        let weights: [(SessionMode, Double)] = [
            (.natural, 1),
            (.cyclicSigh, experience < 0.2 ? 0 : 0.8),
            (.box, experience < 0.5 ? 0 : 0.6),
        ]
        var pick = rng.unit() * weights.reduce(0) { $0 + $1.1 }
        for (mode, weight) in weights {
            pick -= weight
            if pick < 0 { return mode }
        }
        return .natural
    }
}

struct SplitMix64 {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// 0..<1
    mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }

    mutating func chance(_ p: Double) -> Bool {
        unit() < p
    }

    mutating func int(in range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.count))
    }
}
#endif
