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
            title = "A break of \(Format.count(ring.restDays, "day"))"
            facts = [Fact(name: "From", value: start.formatted(style(.dateTime.weekday(.wide).day().month(.wide))))]
        case (.dormant, .month):
            title = "\(start.formatted(style(.dateTime.month(.wide).year()))), a quiet month"
        case (.dormant, .year):
            title = "\(start.formatted(style(.dateTime.year()))), a quiet year"
        case (.growth, .sit):
            title = start.formatted(style(.dateTime.weekday(.wide).day().month(.wide).year()))
            facts.append(Fact(name: "Began", value: start.formatted(style(.dateTime.hour().minute()))))
            if let sit {
                facts.append(Fact(name: "Practice", value: sit.mode.title))
                if let timing = sit.mode.storedTiming(sit.timing).flatMap(sit.mode.timingLabel) {
                    facts.append(Fact(name: "Timing", value: timing))
                }
            }
            facts.append(Fact(name: "Sat", value: Format.sitLength(seconds: ring.minutes * 60)))
            if let sit, sit.plannedSeconds > 0 {
                facts.append(Fact(name: "Planned", value: Format.sitLength(seconds: sit.plannedSeconds)))
                if sit.extraSeconds >= 1 {
                    facts.append(Fact(name: "After the bell", value: Format.sitLength(seconds: sit.extraSeconds)))
                }
            }
            facts.append(Fact(name: "Returns", value: Format.number(ring.returns)))
            if ring.returns > 0, ring.minutes >= 1 {
                facts.append(Fact(name: "Returns a minute", value: (Double(ring.returns) / ring.minutes)
                    .formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: "en_US")))))
            }
            if let sit {
                if let pauses = Format.pauses(sit.pauses) { facts.append(Fact(name: "Pauses", value: pauses)) }
                if let before = Mood(stored: sit.moodBefore) { facts.append(Fact(name: "Felt before", value: before.title)) }
                if let after = Mood(stored: sit.moodAfter) { facts.append(Fact(name: "Felt after", value: after.title)) }
            }
        case (.growth, .month), (.growth, .year):
            title = ring.span == .month
                ? start.formatted(style(.dateTime.month(.wide).year())) : start.formatted(style(.dateTime.year()))
            facts = [
                Fact(name: "Sits", value: Format.number(ring.sits)),
                Fact(name: "Practice", value: Format.practiceTime(minutes: ring.minutes)),
                Fact(name: "Returns", value: Format.number(ring.returns)),
            ]
            if ring.sits > 0 {
                facts.append(Fact(name: "Average sit", value: Format.sitLength(seconds: ring.minutes * 60 / Double(ring.sits))))
            }
            // How the time was shared, when more than one practice or timing went into it.
            if ring.segments.count > 1 {
                for segment in ring.segments.sorted(by: { $0.fraction > $1.fraction }) {
                    guard let name = segment.group.flatMap(label) else { continue }
                    let share = Int((segment.fraction * 100).rounded())
                    facts.append(Fact(name: name, value: "\(Format.practiceTime(minutes: segment.fraction * ring.minutes)) · \(share)%"))
                }
            }
        }
    }
}
