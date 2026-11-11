import Foundation

/// The sapwood holds the last four weeks, so each day a few rings slip into the heartwood. On the
/// day's first look at the tree, those rings are shown going in: each one slides and darkens into
/// the month (or year) ring it joins, while the rest of the tree makes room.
struct HeartwoodMerge: Equatable {
    struct Move: Equatable {
        var ring: TreeRing
        var inner: Double
        var outer: Double
        /// Whether the ring joins another, rather than staying itself and only moving.
        var joins: Bool
    }

    var moves: [Move]
    /// A month whose every sit has now gone into the heartwood, to be named while the merge plays.
    var settledMonth: Date?

    /// How the tree laid out as of `before` turns into the same sits laid out `now`; nil when no
    /// ring has gone into the heartwood in between. Sits after `before` are left out of both, so
    /// they simply appear once it's done.
    init?(sources: [RingSource], marksGaps: Bool, before: Date, now: Date = .now, calendar: Calendar = .current) {
        let seen = sources.filter { $0.date <= before }
        let old = RingLayout.rings(for: seen, marksGaps: marksGaps, now: before, calendar: calendar)
        let new = RingLayout.rings(for: seen, marksGaps: marksGaps, now: now, calendar: calendar)
        self.init(from: old, to: new, calendar: calendar)
    }

    init?(from old: [TreeRing], to new: [TreeRing], calendar: Calendar = .current) {
        var anyJoins = false
        moves = old.map { ring in
            if let same = new.first(where: { $0.start == ring.start && $0.span == ring.span && $0.kind == ring.kind }) {
                return Move(ring: ring, inner: same.inner, outer: same.outer, joins: false)
            }
            guard let start = ring.start,
                  let home = new.first(where: { Self.holds($0, start, calendar: calendar) && $0.span != .sit })
            else { return Move(ring: ring, inner: ring.inner, outer: ring.outer, joins: false) }
            anyJoins = true
            return Move(ring: ring, inner: home.inner, outer: home.outer, joins: true)
        }
        guard anyJoins else { return nil }
        // A month is settled once none of its sits is left in the sapwood.
        let monthsLeft = Set(new.filter { $0.span == .sit && $0.kind == .growth }.compactMap(\.start)
            .compactMap { calendar.dateInterval(of: .month, for: $0)?.start })
        settledMonth = moves.filter { $0.joins && $0.ring.span == .sit && $0.ring.kind == .growth }
            .compactMap { $0.ring.start.flatMap { calendar.dateInterval(of: .month, for: $0)?.start } }
            .filter { !monthsLeft.contains($0) }
            .max()
    }

    /// Whether a merged ring's time takes in a date.
    private static func holds(_ ring: TreeRing, _ date: Date, calendar: Calendar) -> Bool {
        guard let start = ring.start else { return false }
        let component: Calendar.Component = ring.span == .year ? .year : .month
        guard let interval = calendar.dateInterval(of: component, for: start) else { return false }
        return interval.contains(date)
    }

    /// The tree `progress` (0...1) of the way through the merge.
    func rings(at progress: Double) -> [TreeRing] {
        let p = min(max(progress, 0), 1)
        let eased = p * p * (3 - 2 * p)
        return moves.map { move in
            var ring = move.ring
            ring.inner += (move.inner - ring.inner) * eased
            ring.outer += (move.outer - ring.outer) * eased
            if move.joins && ring.span == .sit { ring.merging = eased }
            return ring
        }
    }

    /// "October has settled into the heartwood."
    func settledLine(now: Date = .now, calendar: Calendar = .current) -> String? {
        guard let settledMonth else { return nil }
        let sameYear = calendar.component(.year, from: settledMonth) == calendar.component(.year, from: now)
        var style = sameYear ? Date.FormatStyle.dateTime.month(.wide) : .dateTime.month(.wide).year()
        style.timeZone = calendar.timeZone
        let name = settledMonth.formatted(style)
        return String(localized: "\(name) has settled into the heartwood.", comment: "Home, the line under the tree once a month's sits have merged into the heartwood; the month, or month and year, e.g. 'October' or 'October 2025'")
    }
}
