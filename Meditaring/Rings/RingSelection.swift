import Foundation

/// What can be picked out on a tree, and how a finger moves from one pick to the next.
///
/// On the home screen a pick is a day: every sit ring grown on one day goes together, so a day
/// of several short sits is one target rather than several slivers. Exploring a tree, each ring
/// is its own pick. Breaks, months and years are always picked alone.
enum RingSelection {
    /// The tree split into picks, from the pith outward: each a run of ring indices.
    static func picks(in rings: [TreeRing], byDay: Bool, calendar: Calendar = .current) -> [ClosedRange<Int>] {
        var picks: [ClosedRange<Int>] = []
        for (index, ring) in rings.enumerated() {
            if byDay, let last = picks.last, last.upperBound == index - 1,
               sameDay(rings[last.lowerBound], ring, calendar: calendar) {
                picks[picks.count - 1] = last.lowerBound...index
            } else {
                picks.append(index...index)
            }
        }
        return picks
    }

    /// The pick holding ring `index`, if any.
    static func pick(holding index: Int, in rings: [TreeRing], byDay: Bool,
                     calendar: Calendar = .current) -> ClosedRange<Int>? {
        picks(in: rings, byDay: byDay, calendar: calendar).first { $0.contains(index) }
    }

    /// The pick `by` steps from `current`, outward (newer) for positive steps, held at either end.
    /// With nothing picked, stepping starts from the newest ring.
    static func step(from current: ClosedRange<Int>?, by steps: Int, in rings: [TreeRing], byDay: Bool,
                     calendar: Calendar = .current) -> ClosedRange<Int>? {
        let picks = picks(in: rings, byDay: byDay, calendar: calendar)
        guard !picks.isEmpty else { return nil }
        guard let current, let at = picks.firstIndex(where: { $0.overlaps(current) }) else { return picks.last }
        return picks[min(max(at + steps, 0), picks.count - 1)]
    }

    /// Whether two rings are sits grown on the same day.
    private static func sameDay(_ a: TreeRing, _ b: TreeRing, calendar: Calendar) -> Bool {
        guard a.kind == .growth, b.kind == .growth, a.span == .sit, b.span == .sit,
              let first = a.start, let second = b.start else { return false }
        return calendar.isDate(first, inSameDayAs: second)
    }

    /// The ring at `r` units from the pith, or failing that the nearest one within `tolerance`
    /// units of it, so a ring thinner than a finger can still be tapped. Nil on the pith.
    static func ring(atRadius r: Double, in rings: [TreeRing], tolerance: Double) -> Int? {
        guard r >= RingLayout.pithRadius else { return nil }
        if let inside = rings.firstIndex(where: { r >= $0.inner && r < $0.outer }) { return inside }
        let nearest = rings.indices.min { distance(r, to: rings[$0]) < distance(r, to: rings[$1]) }
        return nearest.flatMap { distance(r, to: rings[$0]) <= tolerance ? $0 : nil }
    }

    private static func distance(_ r: Double, to ring: TreeRing) -> Double {
        r < ring.inner ? ring.inner - r : max(0, r - ring.outer)
    }

    /// What a pick holds, in a line or two: a single ring describes itself, and a day of several
    /// sits sums them up: "Tue 3 Nov · 3 sits · 34 min · 9 returns".
    static func describe(_ pick: ClosedRange<Int>, in rings: [TreeRing], calendar: Calendar = .current) -> String {
        guard rings.indices.contains(pick.lowerBound), rings.indices.contains(pick.upperBound) else { return "" }
        let held = Array(rings[pick])
        guard held.count > 1, let start = held[0].start else { return held[0].describe(calendar: calendar) }
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        style.timeZone = calendar.timeZone
        let minutes = held.reduce(0) { $0 + $1.minutes }
        let line = [start.formatted(style), Format.count(held.count, "sit"), Format.sitLength(seconds: minutes * 60),
                    Format.count(held.reduce(0) { $0 + $1.returns }, "return")].joined(separator: " · ")
        let knots = held.flatMap(\.knots).map { "\n\($0.title)." }.joined()
        let notes = held.map(\.note).filter { !$0.isEmpty }.map { "\n\u{201C}\($0)\u{201D}" }.joined()
        return line + knots + notes
    }
}
