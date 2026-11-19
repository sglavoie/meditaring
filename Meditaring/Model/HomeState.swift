import Foundation

/// What the home screen decides from the sits, the date and the settings: the welcome, the hint to
/// tell, the year to offer, today's day of the starting plan, whether undo is offered, and what the
/// line under the tree says. A plain value, so each decision is tested without a view
/// (`HomeStateTests`); `HomeView` builds one from what it holds and shows what it says.
struct HomeState {
    /// What can be open over the trees. With any of them open, the trees aren't what's looked at.
    enum Cover: Hashable, CaseIterable {
        case sit, intro, guide, settings, lastSit, practiceSettings, stats, explore, key, year
    }

    /// Every sit, oldest first, including the accidental starts that grew no ring.
    var sits: [Sit]
    /// What's open over the trees now.
    var covers: Set<Cover> = []
    /// When the starting plan began (`StartingPlan.startedKey`), 0 for none under way.
    var planStarted = 0.0
    /// The hints already told or found (`TreeHint.seenKey`), and when one was last told (`TreeHint.shownAtKey`).
    var hintsSeen = ""
    var hintShownAt = 0.0
    /// The last year of sitting told as it came round (`YearOfRings.celebratedKey`).
    var yearsCelebrated = 0
    var reduceMotion = false
    var now = Date.now
    var calendar = Calendar.current

    /// The sits that grew a ring.
    var kept: [Sit] {
        sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
    }

    /// The latest sit that grew a ring, which can be corrected or deleted.
    var lastSit: Sit? {
        sits.last { $0.sitSeconds >= Sit.minimumSeconds }
    }

    /// A fresh-start greeting after several days without a sit, on every page until the next one.
    var welcome: String? {
        Welcome.line(lastSitAt: lastSit?.startedAt, now: now, calendar: calendar)
    }

    /// Today's day of the starting plan, if one is under way.
    var planToday: StartingPlan.Today? {
        guard let start = StartingPlan.startDate(planStarted) else { return nil }
        return StartingPlan.today(sitDates: kept.map(\.startedAt), startedAt: start, now: now, calendar: calendar)
    }

    /// Shaking offers to undo or redo only from the trees themselves, with nothing open over them.
    var offersUndo: Bool { covers.isEmpty }

    /// What the trees can do that nothing on screen says, told once each as the sits build up,
    /// and only with nothing open over the trees.
    var hint: TreeHint? {
        guard offersUndo else { return nil }
        // A replay is a motion, so with Reduce Motion there's none to tell of.
        let seen = TreeHint.decode(hintsSeen).union(reduceMotion ? [.replay] : [])
        return TreeHint.next(sitsKept: kept.count, seen: seen,
                             lastShown: hintShownAt > 0 ? Date(timeIntervalSince1970: hintShownAt) : nil,
                             now: now, calendar: calendar)
    }

    /// The year of sitting to tell, on the first look after an anniversary of the first sit: once,
    /// and only within a month of it. `forced` tells that year whatever the calendar says.
    func yearToOffer(forced: Int? = nil) -> YearOfRings? {
        let records = kept.map(\.record)
        guard let number = forced ?? YearOfRings.due(firstSit: records.first?.date, celebrated: yearsCelebrated,
                                                     now: now, calendar: calendar)
        else { return nil }
        return YearOfRings(number: number, records: records, calendar: calendar)
    }

    /// What the line under a tree says now, in `TreeLine`'s order: a group tapped (its `label` and
    /// totals), the welcome, a month settled into the heartwood, a hint, else the tree's totals.
    /// `mode` is the practice the tree is of, nil for the tree of all practice.
    static func treeLine(highlight: (label: String, stats: RingStats)?, welcome: String?, settled: String?,
                         hint: TreeHint?, total: RingStats, mode: SessionMode?) -> TreeLine {
        TreeLine.pick(highlight: highlight.map { "\($0.label) · \(describe($0.stats))" }, welcome: welcome,
                      settled: settled, hint: hint, totals: totals(total, mode: mode))
    }

    /// A tree's totals, or where its first ring will grow.
    static func totals(_ total: RingStats, mode: SessionMode?) -> String {
        guard total.sits > 0 else {
            guard let mode else {
                return String(localized: "Your first ring will grow here.", comment: "Home, under the tree of all practice: no sit kept yet")
            }
            return String(localized: "Your first \(mode.titleInSentence) ring will grow here.", comment: "Home, under a practice's tree: no sit of it kept yet; the practice as named mid-sentence, 'body scan'")
        }
        return describe(total)
    }

    /// Counts on one line, the time they add up to on the next: "1,757 sits · 3,906 returns".
    static func describe(_ stats: RingStats) -> String {
        "\(Format.count(stats.sits, .sit)) · \(Format.count(stats.returns, .return))\n"
            + Format.practiceTime(minutes: stats.minutes)
    }
}
