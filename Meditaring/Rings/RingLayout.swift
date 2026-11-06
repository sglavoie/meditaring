import Foundation

struct RingSource: Sendable, Equatable {
    var date: Date
    var minutes: Double
    /// Where each catch fell within the sit, 0...1 (drawn clockwise from twelve o'clock).
    var catchFractions: [Double]
    /// Decides the ring's wood tone. Nil draws the plain default wood.
    var mode: SessionMode? = nil
    /// What the ring can be highlighted by: its mode on the global tree, its timing on a mode's.
    var group: String? = nil
    /// A quiet milestone this sit reached, which leaves a knot in the wood for good.
    var milestone: String? = nil
    /// The word carved into the sit's ring, if any.
    var note: String = ""
}

struct TreeRing: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        /// Practice: one sit, or a month or year of them.
        case growth
        /// A break: two or more days without sitting among recent sits, or an empty month or
        /// year in the heartwood. It never damages the tree.
        case dormant
    }

    /// How much time one ring stands for.
    enum Span: Sendable, Equatable {
        case sit, month, year
    }

    /// A share of the ring's practice. A sit is one segment; a month of mixed practice is one
    /// arc per mode (or timing), sized by its minutes.
    /// A milestone grown into the wood: a small dark knot that stays, even once its sit has
    /// merged into a month or a year.
    struct Knot: Sendable, Equatable {
        /// Where round the ring it sits, 0...1 clockwise from twelve o'clock.
        var fraction: Double
        var title: String
    }

    struct Segment: Sendable, Equatable {
        var mode: SessionMode?
        var group: String?
        /// Share of the ring's minutes, 0...1. A ring's segments add up to 1.
        var fraction: Double
    }

    var kind: Kind
    var span: Span
    var inner: Double
    var outer: Double
    /// Where each return fell, for sit rings. Merged rings show `returns` as speckles instead.
    var marks: [Double] = []
    var returns: Int = 0
    var segments: [Segment] = []
    var seed: UInt64
    /// When the ring's time began: the sit's start, or the first day of its month or year. For a
    /// break among recent sits, the first day without a sit.
    var start: Date? = nil
    /// Minutes of practice the ring holds.
    var minutes: Double = 0
    /// Sits the ring holds: one for a sit ring, none for a break.
    var sits: Int = 0
    /// Whole days without a sit, for a break among recent sits.
    var restDays: Int = 0
    /// The season the wood was laid down in, from -1 (winter, darker) to 1 (summer, paler).
    var warmth: Double = 0
    var knots: [Knot] = []
    /// How far this sit ring has gone into the heartwood, 0...1, while a merge is shown.
    var merging: Double = 0
    /// The word carved into a sit ring, if any. Merged rings keep none: the words stay with their sits.
    var note: String = ""

    var width: Double { outer - inner }
    /// Months and years merged into darker wood at the centre.
    var isHeartwood: Bool { span != .sit }
}

/// Lays sits out from the pith outward, in abstract units the view scales to fit.
///
/// Like a real trunk, the tree has pale sapwood around darker heartwood. The sapwood holds the
/// last four weeks, one ring per sit, so recent practice stays readable. Older sits merge into
/// heartwood: a ring per month for this year and last, a ring per year before that. A year of
/// daily practice is then about 30 sit rings and 11 month rings rather than 365 slivers. Someone
/// who sits several times a day keeps fewer days of sapwood, so its rings never crowd into slivers.
enum RingLayout {
    static let pithRadius = 3.0
    static let dormantWidth = 0.5
    /// Days of sapwood, counting today, when it isn't crowded.
    static let sapwoodDays = 28
    /// The most sits the sapwood holds before it gives up its oldest days to the heartwood.
    static let maxSapwoodSits = 42
    /// The sapwood always keeps at least the last week, however many sits it holds.
    static let minSapwoodDays = 7
    /// Heartwood may be at most this many times as wide as the sapwood, so recent sits keep at
    /// least 40% of the radius however old the tree gets.
    static let maxHeartwoodRatio = 1.5

    static func growthWidth(minutes: Double) -> Double {
        min(12, 1.2 + 0.9 * max(0, minutes))
    }

    /// Merged rings grow with the square root of their minutes, so a year of practice is wider
    /// than a month but nowhere near twelve months wide.
    static func mergedWidth(minutes: Double) -> Double {
        1.7 * max(0, minutes).squareRoot()
    }

    /// `marksGaps` draws dormant rings for breaks. Only the global tree does: nobody does every
    /// practice every day, so a gap in one mode means nothing.
    static func rings(for sources: [RingSource], marksGaps: Bool = true,
                      now: Date = .now, calendar: Calendar = .current,
                      southern: Bool = Season.isSouthern()) -> [TreeRing] {
        let sorted = sources.sorted { $0.date < $1.date }
        let firstSapwoodDay = sapwoodStart(for: sorted.map(\.date), now: now, calendar: calendar)
        let split = sorted.firstIndex { $0.date >= firstSapwoodDay } ?? sorted.count
        let old = Array(sorted[..<split])

        var heartwood = heartwoodRings(for: old, before: firstSapwoodDay, now: now,
                                       marksGaps: marksGaps, calendar: calendar, southern: southern)
        let sapwood = sapwoodRings(for: Array(sorted[split...]), after: old.last?.date,
                                   marksGaps: marksGaps, calendar: calendar, southern: southern)

        let sapwoodWidth = sapwood.reduce(0) { $0 + $1.width }
        let heartwoodWidth = heartwood.reduce(0) { $0 + $1.width }
        if sapwoodWidth > 0, heartwoodWidth > maxHeartwoodRatio * sapwoodWidth {
            let squeeze = maxHeartwoodRatio * sapwoodWidth / heartwoodWidth
            heartwood = heartwood.map { ring in
                var ring = ring
                ring.outer = ring.inner + ring.width * (ring.kind == .growth ? squeeze : 1)
                return ring
            }
        }

        // Stack them from the pith outward.
        var radius = pithRadius
        return (heartwood + sapwood).map { ring in
            var ring = ring
            let width = ring.width
            ring.inner = radius
            ring.outer = radius + width
            radius += width
            return ring
        }
    }

    /// The first day of the sapwood: four weeks back, or fewer whole days when those weeks hold
    /// more than `maxSapwoodSits` sits, but never less than a week. `dates` are in order.
    static func sapwoodStart(for dates: [Date], now: Date = .now, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        func start(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -(days - 1), to: today) ?? today }
        var days = sapwoodDays
        while days > minSapwoodDays {
            let from = start(days)
            let held = dates.count - (dates.firstIndex { $0 >= from } ?? dates.count)
            guard held > maxSapwoodSits else { break }
            days -= 1
        }
        return start(days)
    }

    /// One ring per sit, with a dormant line before each break of two or more days.
    private static func sapwoodRings(for sources: [RingSource], after previous: Date?,
                                     marksGaps: Bool, calendar: Calendar, southern: Bool) -> [TreeRing] {
        var rings: [TreeRing] = []
        var previousDay = previous.map { calendar.startOfDay(for: $0) }
        for source in sources {
            let day = calendar.startOfDay(for: source.date)
            if marksGaps, let previousDay,
               let gap = calendar.dateComponents([.day], from: previousDay, to: day).day, gap >= 2 {
                rings.append(TreeRing(kind: .dormant, span: .sit, inner: 0, outer: dormantWidth,
                                      seed: seed(for: day),
                                      start: calendar.date(byAdding: .day, value: 1, to: previousDay),
                                      restDays: gap - 1))
            }
            rings.append(TreeRing(kind: .growth, span: .sit,
                                  inner: 0, outer: growthWidth(minutes: source.minutes),
                                  marks: source.catchFractions.map { min(max($0, 0), 1) },
                                  returns: source.catchFractions.count,
                                  segments: [TreeRing.Segment(mode: source.mode, group: source.group, fraction: 1)],
                                  seed: seed(for: source.date),
                                  start: source.date, minutes: source.minutes, sits: 1,
                                  warmth: Season.warmth(of: source.date, southern: southern, calendar: calendar),
                                  knots: knots(of: [source]), note: source.note))
            previousDay = day
        }
        return rings
    }

    /// Year rings before last year, then month rings, up to the sapwood. Widths are natural
    /// here; `rings(for:)` squeezes them if the heartwood would crowd out the sapwood.
    private static func heartwoodRings(for sources: [RingSource], before sapwoodStart: Date, now: Date,
                                       marksGaps: Bool, calendar: Calendar, southern: Bool) -> [TreeRing] {
        guard let first = sources.first,
              let lastYearStart = calendar.date(byAdding: .year, value: -1,
                                                to: calendar.dateInterval(of: .year, for: now)?.start ?? now),
              let end = calendar.date(byAdding: .day, value: -1, to: sapwoodStart)
        else { return [] }

        var periods: [(span: TreeRing.Span, interval: DateInterval)] = []
        var cursor = first.date
        while cursor <= end {
            let span: TreeRing.Span = cursor < lastYearStart ? .year : .month
            guard let interval = calendar.dateInterval(of: span == .year ? .year : .month, for: cursor) else { break }
            periods.append((span, interval))
            cursor = interval.end
        }

        var remaining = sources[...]
        return periods.compactMap { period in
            let count = remaining.prefix { $0.date < period.interval.end }.count
            let inPeriod = remaining.prefix(count)
            remaining = remaining.dropFirst(count)
            guard !inPeriod.isEmpty else {
                return marksGaps
                    ? TreeRing(kind: .dormant, span: period.span, inner: 0, outer: dormantWidth,
                               seed: seed(for: period.interval.start), start: period.interval.start)
                    : nil
            }
            let minutes = inPeriod.reduce(0) { $0 + $1.minutes }
            return TreeRing(kind: .growth, span: period.span,
                            inner: 0, outer: mergedWidth(minutes: minutes),
                            returns: inPeriod.reduce(0) { $0 + $1.catchFractions.count },
                            segments: segments(of: Array(inPeriod), minutes: minutes),
                            seed: seed(for: period.interval.start),
                            start: period.interval.start, minutes: minutes, sits: inPeriod.count,
                            // A year holds every season, so only a month keeps one.
                            warmth: period.span == .month
                                ? Season.warmth(of: period.interval.start.addingTimeInterval(period.interval.duration / 2),
                                                southern: southern, calendar: calendar)
                                : 0,
                            knots: knots(of: Array(inPeriod)))
        }
    }

    /// One knot per milestone, each at its own place round the ring, the same wherever its sit
    /// has merged to.
    static func knots(of sources: [RingSource]) -> [TreeRing.Knot] {
        sources.compactMap { source in
            source.milestone.map { TreeRing.Knot(fraction: knotFraction(seed(for: source.date)), title: $0) }
        }
    }

    /// A settled, repeatable place round the ring for a sit's knot.
    static func knotFraction(_ seed: UInt64) -> Double {
        var rng = SplitMix64(seed: seed ^ 0x9E37_79B9_7F4A_7C15)
        return rng.unit()
    }

    /// One segment per group, in the order each was first sat, sized by minutes.
    private static func segments(of sources: [RingSource], minutes total: Double) -> [TreeRing.Segment] {
        var segments: [TreeRing.Segment] = []
        for source in sources {
            let share = total > 0 ? source.minutes / total : 1 / Double(sources.count)
            if let i = segments.firstIndex(where: { $0.group == source.group && $0.mode == source.mode }) {
                segments[i].fraction += share
            } else {
                segments.append(TreeRing.Segment(mode: source.mode, group: source.group, fraction: share))
            }
        }
        return segments
    }

    static func seed(for date: Date) -> UInt64 {
        UInt64(bitPattern: Int64(date.timeIntervalSince1970 * 1000))
    }
}

/// Totals for a tree, or for one group of its sits.
struct RingStats: Sendable, Equatable {
    var group: String?
    var sits = 0
    var minutes = 0.0
    var returns = 0

    static func total(of sources: [RingSource]) -> RingStats {
        sources.reduce(into: RingStats()) { $0.add($1) }
    }

    /// One entry per group, in the order each was first sat. Ungrouped sits are left out.
    static func byGroup(_ sources: [RingSource]) -> [RingStats] {
        var order: [String] = []
        var stats: [String: RingStats] = [:]
        for source in sources.sorted(by: { $0.date < $1.date }) {
            guard let group = source.group else { continue }
            if stats[group] == nil {
                order.append(group)
                stats[group] = RingStats(group: group)
            }
            stats[group]?.add(source)
        }
        return order.compactMap { stats[$0] }
    }

    private mutating func add(_ source: RingSource) {
        sits += 1
        minutes += source.minutes
        returns += source.catchFractions.count
    }
}
