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
                let nth = ordinal(count)
                lines.append(practice.map {
                    String(localized: "Your \(nth) sit of \($0)",
                           comment: "A knot in a practice's own tree: the sit count reached, as an ordinal ('10th'), and the practice as named mid-sentence ('body scan')")
                } ?? String(localized: "Your \(nth) sit", comment: "A knot in the tree: the sit count reached, as an ordinal ('100th')"))
            }
            var passed = 0
            while let anniversary = calendar.date(byAdding: .year, value: years, to: firstDay), source.date >= anniversary {
                passed = years
                years += 1
            }
            if passed > 0 {
                lines.append(Self.yearsSinceFirst(passed))
            }
            source.milestone = lines.isEmpty ? nil : lines.joined(separator: ". ")
            return source
        }
    }

    /// The line for the first sit `years` after the first ring. The first ten read in words, each
    /// a whole sentence, as a number spelled at the start of one would need a capital the
    /// formatter doesn't give; later ones read in digits.
    static func yearsSinceFirst(_ years: Int) -> String {
        switch years {
        case 1: String(localized: "A year since your first ring", comment: "A knot in the tree: the first sit a year after the first ring")
        case 2: String(localized: "Two years since your first ring", comment: "A knot in the tree: the first sit 2 years after the first ring")
        case 3: String(localized: "Three years since your first ring", comment: "A knot in the tree: the first sit 3 years after the first ring")
        case 4: String(localized: "Four years since your first ring", comment: "A knot in the tree: the first sit 4 years after the first ring")
        case 5: String(localized: "Five years since your first ring", comment: "A knot in the tree: the first sit 5 years after the first ring")
        case 6: String(localized: "Six years since your first ring", comment: "A knot in the tree: the first sit 6 years after the first ring")
        case 7: String(localized: "Seven years since your first ring", comment: "A knot in the tree: the first sit 7 years after the first ring")
        case 8: String(localized: "Eight years since your first ring", comment: "A knot in the tree: the first sit 8 years after the first ring")
        case 9: String(localized: "Nine years since your first ring", comment: "A knot in the tree: the first sit 9 years after the first ring")
        case 10: String(localized: "Ten years since your first ring", comment: "A knot in the tree: the first sit 10 years after the first ring")
        default: String(localized: "\(years) years since your first ring", comment: "A knot in the tree: the first sit 11 or more years after the first ring")
        }
    }

    /// "100th", in the meditator's language.
    static func ordinal(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: n)) ?? Format.number(n)
    }
}
