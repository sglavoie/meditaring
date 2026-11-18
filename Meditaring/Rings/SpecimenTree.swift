import Foundation

/// A made-up tree of all practice, two and a half years old, for the key to the wood: it holds one
/// of everything a tree can show, so each feature can be pointed out on real wood rather than
/// described. The same tree every time it's opened, grown up to today.
struct SpecimenTree {
    /// One thing the wood shows, and the ring that shows it.
    struct Feature: Identifiable, Equatable {
        enum ID: String, CaseIterable { case sit, returns, carved, gap, month, quietMonth, year, knot, woods }
        var id: ID
        var title: String
        var text: String
        /// The ring to outline, if this feature is one ring.
        var ring: Int?
        /// Where round that ring to look, 0...1 clockwise from twelve o'clock.
        var fraction = 0.12
        /// How close in to look.
        var zoom = 1.0
    }

    let data: TreeData
    let features: [Feature]

    /// The word carved into one of the specimen's recent sits.
    static var carvedWord: String { String(localized: "rain on the window", comment: "The tree's key: the word carved into one of the made-up tree's sits, as a meditator might write it") }

    init(now: Date = .now, calendar: Calendar = .current) {
        let sources = Self.sources(now: now, calendar: calendar)
        data = TreeData(sources: sources, marksGaps: true, now: now)
        features = Self.pointOut(in: data.rings)
    }

    /// Sits on about two days in three, mixed between the practices, with one quiet month a year
    /// ago, a break of a few days in the sapwood and a word carved a few days back.
    static func sources(now: Date, calendar: Calendar) -> [RingSource] {
        var random = SplitMix64(seed: 0x5EED_0F_A11)
        let today = calendar.startOfDay(for: now)
        let modes = SessionMode.allCases
        let quietMonth = calendar.dateInterval(of: .month, for: calendar.date(byAdding: .month, value: -13, to: today)!)!
        var sources: [RingSource] = []
        for daysAgo in stride(from: 900, through: 1, by: -1) {
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: today)!
            let recent = daysAgo <= 8
            if quietMonth.contains(day) || (9...12).contains(daysAgo) { continue }
            if !recent && random.unit() < 0.35 { continue }
            let minutes = [5.0, 10, 10, 15, 20][Int(random.unit() * 5) % 5]
            let returns = Int(random.unit() * 7)
            let catches = (0..<returns).map { _ in random.unit() }.sorted()
            // The cyclic sigh, the app's own breath, a little more often than the rest.
            let mode = random.unit() < 0.3 ? SessionMode.cyclicSigh : modes[Int(random.unit() * Double(modes.count)) % modes.count]
            let date = day.addingTimeInterval((6.5 + random.unit() * 14) * 3600)
            sources.append(RingSource(date: date, minutes: minutes, catchFractions: catches, mode: mode,
                                      group: mode.rawValue, note: daysAgo == 3 ? carvedWord : ""))
        }
        return Milestones.mark(sources, calendar: calendar)
    }

    /// Each feature, with the ring of the specimen that shows it best.
    static func pointOut(in rings: [TreeRing]) -> [Feature] {
        func last(_ test: (TreeRing) -> Bool) -> Int? { rings.lastIndex(where: test) }
        let sits = rings.indices.filter { rings[$0].kind == .growth && rings[$0].span == .sit }
        let sit = sits.last { rings[$0].note.isEmpty && rings[$0].marks.count <= 2 }
        let returns = sits.max { rings[$0].marks.count < rings[$1].marks.count }
        let carved = last { !$0.note.isEmpty }
        let gap = last { $0.kind == .dormant && $0.span == .sit }
        let months = rings.indices.filter { rings[$0].kind == .growth && rings[$0].span == .month }
        let month = months.isEmpty ? nil : months[months.count / 2]
        let quietMonth = last { $0.kind == .dormant && $0.span == .month }
        let year = last { $0.kind == .growth && $0.span == .year }
        let knot = last { !$0.knots.isEmpty }
        return [
            Feature(id: .sit, title: String(localized: "A sit", comment: "The tree's key, a part of the wood's name: a sit's ring"),
                    text: String(localized: "Each sit grows a ring in the pale outer wood. A longer sit grows a wider ring.", comment: "The tree's key, what this part of the wood means"),
                    ring: sit, zoom: 4),
            Feature(id: .returns, title: String(localized: "Returns", comment: "Explore and the tree's key: the returns in a ring, each a small mark, as a detail's name or a part of the wood"),
                    text: String(localized: "Each small mark is a return: a moment you noticed you had drifted, and came back. More or fewer is neither better nor worse.", comment: "The tree's key, what this part of the wood means"),
                    ring: returns, fraction: returns.flatMap { rings[$0].marks.first } ?? 0.12, zoom: 4),
            Feature(id: .carved, title: String(localized: "A carved word", comment: "The tree's key, a part of the wood's name: a word cut into a ring"),
                    text: String(localized: "A word or a line kept with a sit, cut into its ring along the wood.", comment: "The tree's key, what this part of the wood means"),
                    ring: carved, fraction: 0, zoom: 4),
            Feature(id: .gap, title: String(localized: "A break", comment: "The tree's key, a part of the wood's name: the thin dark line of days without a sit"),
                    text: String(localized: "Two or more days without a sit leave a thin dark line, on the tree of all practice. It takes nothing away.", comment: "The tree's key, what this part of the wood means"),
                    ring: gap, zoom: 4),
            Feature(id: .month, title: String(localized: "A month", comment: "The tree's key, a part of the wood's name: a month's ring in the heartwood"),
                    text: String(localized: "After four weeks, sits settle into the darker heartwood: a ring for each month of this year and last. Their returns show as speckles.", comment: "The tree's key, what this part of the wood means"),
                    ring: month, zoom: 1.8),
            Feature(id: .quietMonth, title: String(localized: "A quiet month", comment: "The tree's key, a part of the wood's name: a month without a sit"),
                    text: String(localized: "A month without a sit is a thin line in the heartwood, nothing more.", comment: "The tree's key, what this part of the wood means"),
                    ring: quietMonth, zoom: 1.8),
            Feature(id: .year, title: String(localized: "A year", comment: "The tree's key, a part of the wood's name: a year's ring"),
                    text: String(localized: "Before last year, a ring for each year. Old practice is gathered up, never lost.", comment: "The tree's key, what this part of the wood means"),
                    ring: year, zoom: 1.4),
            Feature(id: .knot, title: String(localized: "A knot", comment: "The tree's key, a part of the wood's name: a milestone's knot"),
                    text: String(localized: "A milestone, such as the 100th sit or the first after a year of sitting, leaves a knot that stays for good.", comment: "The tree's key, what this part of the wood means"),
                    ring: knot, fraction: knot.flatMap { rings[$0].knots.last?.fraction } ?? 0.12, zoom: 3),
            Feature(id: .woods, title: String(localized: "Wood and seasons", comment: "The tree's key, a part of the wood's name: the colours of the wood"),
                    text: String(localized: "Each practice grows its own wood on its own tree. The tree of all practice is one wood, and choosing a practice under it shows that practice’s rings in its wood. Wood from summer is paler, wood from towards winter darker.", comment: "The tree's key, what this part of the wood means")),
        ].filter { $0.id == .woods || $0.ring != nil }
    }
}
