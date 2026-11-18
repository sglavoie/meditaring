import Foundation

/// Everything one tree draws and counts, worked out once per change to the sits rather than on
/// every redraw: swiping between trees, a highlight fading or a ring being replayed redraws the
/// tree every frame, and laying out years of sits each time would make that stutter.
struct TreeData: Equatable {
    var sources: [RingSource]
    var rings: [TreeRing]
    var groups: [RingStats]
    var total: RingStats
    /// The tree of all practice, grown as one wood (see `TreeRingView.oneWood`). It's the tree that
    /// marks the breaks between days; a practice's own tree leaves them to it.
    var oneWood: Bool

    init(sources: [RingSource], marksGaps: Bool, now: Date = .now) {
        self.sources = sources
        oneWood = marksGaps
        rings = RingLayout.rings(for: sources, marksGaps: marksGaps, now: now)
        groups = RingStats.byGroup(sources)
        total = RingStats.total(of: sources)
    }

    init(scope: TreeScope, sits: [Sit], now: Date = .now) {
        self.init(sources: scope.sources(from: sits), marksGaps: scope == .all, now: now)
    }
}

extension TreeScope {
    /// The rings this tree grows from: sits long enough to keep, grouped by mode on the tree of
    /// all practice and by timing on a mode's own.
    func sources(from sits: [Sit]) -> [RingSource] {
        let grown = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
        return switch mode {
        case nil: Milestones.mark(grown.map { $0.ringSource(group: $0.mode.rawValue) })
        case let mode?: Milestones.mark(grown.filter { $0.mode == mode }
            .map { $0.ringSource(group: mode.storedTiming($0.timing)) }, practice: mode.titleInSentence)
        }
    }
}

/// What the trees depend on in a sit, so they're laid out again only when one of these changes,
/// including a correction to a sit's returns made after it was saved.
struct SitPrint: Equatable {
    var startedAt: Date
    var sitSeconds: Double
    var returns: Int
    var mode: SessionMode
    var timing: String
    var note: String

    init(_ sit: Sit) {
        startedAt = sit.startedAt
        sitSeconds = sit.sitSeconds
        returns = sit.catchOffsets.count
        mode = sit.mode
        timing = sit.timing
        note = sit.note
    }
}

extension TreeRing {
    /// The word carved into a sit's ring, in quotes on a line of its own.
    private var noteLine: String {
        note.isEmpty ? "" : "\n" + String(localized: "\u{201C}\(note)\u{201D}", comment: "The meditator's own words, in the language's quotation marks: a carved word or a reason to sit")
    }

    /// The milestones the ring holds, each on its own line.
    private var knotLines: String {
        knots.map { "\n\($0.title)." }.joined()
    }

    /// One line on what the ring holds, for when it's tapped: "Tue 3 Nov, 07:42 · 10 min · 4 returns".
    func describe(calendar: Calendar = .current) -> String {
        guard let start else { return "" }
        switch (kind, span) {
        case (.dormant, .sit):
            return String(localized: "\(Format.count(restDays, .day)) of rest. Nothing is taken away.", comment: "Tree, the line read when a ring is tapped or reached by VoiceOver: a dormant line, days without a sit, e.g. '3 days of rest'")
        case (.dormant, .month):
            return String(localized: "\(start.formatted(.dateTime.month(.wide).year())): a quiet month.", comment: "Tree, the line read when a ring is tapped or reached by VoiceOver: a month without a sit, e.g. 'March 2025: a quiet month.'")
        case (.dormant, .year):
            return String(localized: "\(start.formatted(.dateTime.year())): a quiet year.", comment: "Tree, the line read when a ring is tapped or reached by VoiceOver: a year without a sit, e.g. '2023: a quiet year.'")
        case (.growth, .sit):
            let when = start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
            return [when, Format.sitLength(seconds: minutes * 60), Format.count(returns, .return)]
                .joined(separator: " · ") + knotLines + noteLine
        case (.growth, .month), (.growth, .year):
            let period = span == .month
                ? start.formatted(.dateTime.month(.wide).year()) : start.formatted(.dateTime.year())
            return "\(period) · \(Format.count(sits, .sit)) · \(Format.count(returns, .return))\n"
                + Format.practiceTime(minutes: minutes) + knotLines
        }
    }
}
