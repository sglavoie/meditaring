import Foundation

/// Quiet milestones: a few sits along the way leave a knot in the wood. No badge, no streak, nothing
/// to lose; just something to find later, the way a knot is found in a plank.
enum Milestones {
    /// The sit counts that leave a knot: a few early ones, then rarer, then every 500.
    static func isMilestone(count: Int) -> Bool {
        [10, 50, 100, 250, 500].contains(count) || (count >= 1000 && count % 500 == 0)
    }

    /// Marks the sits that reached a milestone, counted in the order they were sat: a sit count
    /// above, or the first sit on or after each anniversary of the first. `practice` names the
    /// practice of a practice's own tree; nil counts every sit.
    static func mark(_ sources: [RingSource], practice: String? = nil, calendar: Calendar = .current) -> [RingSource] {
        let sorted = sources.sorted { $0.date < $1.date }
        guard let first = sorted.first else { return [] }
        let firstDay = calendar.startOfDay(for: first.date)
        var years = 1
        return sorted.enumerated().map { index, source in
            var source = source
            let count = index + 1
            var lines: [String] = []
            if isMilestone(count: count) {
                lines.append(practice.map { "Your \(ordinal(count)) sit of \($0)" } ?? "Your \(ordinal(count)) sit")
            }
            var passed = 0
            while let anniversary = calendar.date(byAdding: .year, value: years, to: firstDay), source.date >= anniversary {
                passed = years
                years += 1
            }
            if passed > 0 {
                lines.append(passed == 1 ? "A year since your first ring" : "\(spelled(passed).capitalized) years since your first ring")
            }
            source.milestone = lines.isEmpty ? nil : lines.joined(separator: ". ")
            return source
        }
    }

    static func spelled(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    static func ordinal(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)th"
    }
}
