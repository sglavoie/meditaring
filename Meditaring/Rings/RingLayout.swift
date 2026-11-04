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
}

struct TreeRing: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        /// One sit.
        case growth
        /// A thin line marking two or more days without sitting. It never damages the tree.
        case dormant
    }

    var kind: Kind
    var inner: Double
    var outer: Double
    var marks: [Double]
    var seed: UInt64
    var mode: SessionMode? = nil
    var group: String? = nil

    var width: Double { outer - inner }
}

/// Lays sits out from the pith outward, in abstract units the view scales to fit.
enum RingLayout {
    static let pithRadius = 3.0
    static let dormantWidth = 0.5

    static func growthWidth(minutes: Double) -> Double {
        min(12, 1.2 + 0.9 * max(0, minutes))
    }

    /// `marksGaps` draws a dormant line for each break of two or more days. Only the global tree
    /// does: nobody does every practice every day, so a gap in one mode means nothing.
    static func rings(for sources: [RingSource], marksGaps: Bool = true,
                      calendar: Calendar = .current) -> [TreeRing] {
        var rings: [TreeRing] = []
        var radius = pithRadius
        var previousDay: Date?

        for source in sources.sorted(by: { $0.date < $1.date }) {
            let day = calendar.startOfDay(for: source.date)
            if marksGaps, let previousDay,
               let gap = calendar.dateComponents([.day], from: previousDay, to: day).day,
               gap >= 2 {
                rings.append(TreeRing(kind: .dormant, inner: radius, outer: radius + dormantWidth,
                                      marks: [], seed: seed(for: day)))
                radius += dormantWidth
            }
            let width = growthWidth(minutes: source.minutes)
            rings.append(TreeRing(kind: .growth, inner: radius, outer: radius + width,
                                  marks: source.catchFractions.map { min(max($0, 0), 1) },
                                  seed: seed(for: source.date), mode: source.mode, group: source.group))
            radius += width
            previousDay = day
        }
        return rings
    }

    private static func seed(for date: Date) -> UInt64 {
        UInt64(bitPattern: Int64(date.timeIntervalSince1970 * 1000))
    }
}

/// Totals for a tree, or for one group of its rings.
struct RingStats: Sendable, Equatable {
    var group: String?
    var rings = 0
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
        rings += 1
        minutes += source.minutes
        returns += source.catchFractions.count
    }
}
