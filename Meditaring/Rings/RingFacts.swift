import Foundation

/// The finer details of one ring, line by line, for exploring a tree up close: what a sit's ring
/// holds beyond its date and length, or how a month or a year was shared between practices.
struct RingFacts: Equatable {
    struct Fact: Equatable, Identifiable {
        var name: String
        var value: String
        var id: String { name }
    }

    var title: String
    var facts: [Fact]
    /// Milestones reached, each a line of its own.
    var milestones: [String]
    /// The word carved into a sit's ring.
    var note: String

    /// `sit` is the sit behind a sit ring, when it's found; `label` names a group as its chip does.
    init(ring: TreeRing, sit: SitSnapshot?, label: (String) -> String?, calendar: Calendar = .current) {
        milestones = ring.knots.map(\.title)
        note = ring.note
        facts = []
        guard let start = ring.start else {
            title = ""
            return
        }
        func style(_ base: Date.FormatStyle) -> Date.FormatStyle {
            var base = base
            base.timeZone = calendar.timeZone
            return base
        }
        switch (ring.kind, ring.span) {
        case (.dormant, .sit):
            title = String(localized: "A break of \(Format.count(ring.restDays, .day))", comment: "Explore, a ring's details: title of a dormant line, days without a sit, e.g. 'A break of 3 days'")
            facts = [Fact(name: String(localized: "From", comment: "Explore, a ring's details: the first day of a break"), value: start.formatted(style(.dateTime.weekday(.wide).day().month(.wide))))]
        case (.dormant, .month):
            title = String(localized: "\(start.formatted(style(.dateTime.month(.wide).year()))), a quiet month", comment: "Explore, a ring's details: title of a month without a sit, e.g. 'March 2025, a quiet month'")
        case (.dormant, .year):
            title = String(localized: "\(start.formatted(style(.dateTime.year()))), a quiet year", comment: "Explore, a ring's details: title of a year without a sit, e.g. '2023, a quiet year'")
        case (.growth, .sit):
            title = start.formatted(style(.dateTime.weekday(.wide).day().month(.wide).year()))
            facts.append(Fact(name: String(localized: "Began", comment: "Explore, a ring's details: the time a sit began"), value: start.formatted(style(.dateTime.hour().minute()))))
            if let sit {
                facts.append(Fact(name: String(localized: "Practice", comment: "A detail's name: the practice sat (Last sit, Explore, the stats' picker), or a month's or year's practice time (Explore)"), value: sit.mode.title))
                if let timing = sit.mode.storedTiming(sit.timing).flatMap(sit.mode.timingLabel) {
                    facts.append(Fact(name: String(localized: "Timing", comment: "Explore, a ring's details: a paced practice's counts, e.g. '4 · 4 · 4 · 4 s'"), value: timing))
                }
            }
            facts.append(Fact(name: String(localized: "Sat", comment: "Explore, a ring's details: how long the sit lasted"), value: Format.sitLength(seconds: ring.minutes * 60)))
            if let sit, sit.plannedSeconds > 0 {
                facts.append(Fact(name: String(localized: "Planned", comment: "Explore, a ring's details: the length chosen before the sit"), value: Format.sitLength(seconds: sit.plannedSeconds)))
                if sit.extraSeconds >= 1 {
                    facts.append(Fact(name: String(localized: "After the bell", comment: "Explore, a ring's details: time sat on after the bell"), value: Format.sitLength(seconds: sit.extraSeconds)))
                }
            }
            facts.append(Fact(name: String(localized: "Returns", comment: "Explore and the tree's key: the returns in a ring, each a small mark, as a detail's name or a part of the wood"), value: Format.number(ring.returns)))
            if ring.returns > 0, ring.minutes >= 1 {
                facts.append(Fact(name: String(localized: "Returns a minute", comment: "Explore, a ring's details: returns per minute of the sit"), value: (Double(ring.returns) / ring.minutes)
                    .formatted(.number.precision(.fractionLength(1)))))
            }
            if let sit {
                if let pauses = Format.pauses(sit.pauses) { facts.append(Fact(name: String(localized: "Pauses", comment: "Explore, a ring's details: what paused the sit, and for how long"), value: pauses)) }
                if let before = Mood(stored: sit.moodBefore) { facts.append(Fact(name: String(localized: "Felt before", comment: "Explore, a ring's details: how the meditator felt before the sit"), value: before.title)) }
                if let after = Mood(stored: sit.moodAfter) { facts.append(Fact(name: String(localized: "Felt after", comment: "Explore, a ring's details: how the meditator felt after the sit"), value: after.title)) }
            }
        case (.growth, .month), (.growth, .year):
            title = ring.span == .month
                ? start.formatted(style(.dateTime.month(.wide).year())) : start.formatted(style(.dateTime.year()))
            facts = [
                Fact(name: String(localized: "Sits", comment: "Explore, a ring's details: how many sits a month or year held"), value: Format.number(ring.sits)),
                Fact(name: String(localized: "Practice", comment: "A detail's name: the practice sat (Last sit, Explore, the stats' picker), or a month's or year's practice time (Explore)"), value: Format.practiceTime(minutes: ring.minutes)),
                Fact(name: String(localized: "Returns", comment: "Explore and the tree's key: the returns in a ring, each a small mark, as a detail's name or a part of the wood"), value: Format.number(ring.returns)),
            ]
            if ring.sits > 0 {
                facts.append(Fact(name: String(localized: "Average sit", comment: "Explore, a ring's details: the average length of a month's or year's sits"), value: Format.sitLength(seconds: ring.minutes * 60 / Double(ring.sits))))
            }
            // How the time was shared, when more than one practice or timing went into it.
            if ring.segments.count > 1 {
                for segment in ring.segments.sorted(by: { $0.fraction > $1.fraction }) {
                    guard let name = segment.group.flatMap(label) else { continue }
                    let share = Int((segment.fraction * 100).rounded())
                    facts.append(Fact(name: name, value: "\(Format.practiceTime(minutes: segment.fraction * ring.minutes)) · \(share.formatted(.percent))"))
                }
            }
        }
    }
}
