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
        // Ratings from the last year only, as if they'd just been turned on. Their own generator
        // leaves the rest of the history as it was.
        if start > Date.now.addingTimeInterval(-365 * 86_400) {
            var moods = SplitMix64(seed: UInt64(start.timeIntervalSince1970))
            if moods.chance(0.8) {
                let before = moods.int(in: -2...1)
                // Breathwork lifts the mood a little more, in this made-up history.
                let lift = mode.isBreathPractice ? moods.int(in: 0...2) : moods.int(in: -1...2)
                sit.moodBefore = before
                sit.moodAfter = moods.chance(0.9) ? min(3, before + lift) : nil
            }
        }
        return sit
    }

    /// Starts with natural breath, picks up the cyclic sigh and the body scan, then box breathing,
    /// loving-kindness and open awareness.
    private static func mode(experience: Double, rng: inout SplitMix64) -> SessionMode {
        let weights: [(SessionMode, Double)] = [
            (.natural, 1),
            (.cyclicSigh, experience < 0.2 ? 0 : 0.8),
            (.box, experience < 0.5 ? 0 : 0.6),
            (.bodyScan, experience < 0.2 ? 0 : 0.5),
            (.lovingKindness, experience < 0.5 ? 0 : 0.4),
            (.openAwareness, experience < 0.7 ? 0 : 0.4),
        ]
        var pick = rng.unit() * weights.reduce(0) { $0 + $1.1 }
        for (mode, weight) in weights {
            pick -= weight
            if pick < 0 { return mode }
        }
        return .natural
    }
}
#endif
