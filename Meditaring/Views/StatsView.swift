import Charts
import SwiftData
import SwiftUI

/// The numbers behind the trees, opened by tapping one. Opens on the practice of the page it
/// was tapped from, over the last 30 days; both can be changed.
struct StatsView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @AppStorage("statsPeriod") private var period = StatsPeriod.month
    @AppStorage(PracticeSet.storageKey) private var practiceSet = PracticeSet()
    @State private var mode: SessionMode?

    init(mode: SessionMode?) {
        _mode = State(initialValue: mode)
    }

    private var stats: SitStats {
        SitStats(records: sits.map(\.record), period: period, mode: mode)
    }

    private var periodPicker: some View {
        Picker("Period", selection: $period) {
            ForEach(StatsPeriod.allCases) { Text($0.title).tag($0) }
        }
    }

    var body: some View {
        let stats = stats
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    // Segments while their names fit; a menu once translated names would be cut.
                    ViewThatFits(in: .horizontal) {
                        periodPicker.pickerStyle(.segmented)
                        periodPicker.pickerStyle(.menu)
                    }
                    .frame(maxWidth: .infinity)
                    if stats.sits == 0 {
                        ContentUnavailableView {
                            Label { Text("No sits yet") } icon: { PracticeMark(mode: mode).frame(width: 44, height: 44) }
                        } description: {
                            Text(emptyMessage)
                        }
                            .padding(.top, 40)
                    } else {
                        overview(stats)
                        tiles(stats)
                        if stats.mood.sits > 0 { feelings(stats) }
                        chart(stats)
                        if mode == nil && stats.byMode.count > 1 { practices(stats) }
                        dayParts(stats)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Palette.background.ignoresSafeArea())
            .wrappingInlineTitle(mode?.title ?? String(localized: "All practice", comment: "The tree of every practice together, as a title or a choice"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { practiceMenu }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var emptyMessage: String {
        guard let mode else {
            return switch period {
            case .all: String(localized: "Sits will show here once you've sat.", comment: "Stats, with no sits to show: no sit kept yet")
            case .week: String(localized: "No sits in the last 7 days.", comment: "Stats, with no sits to show: none in the period chosen, the last 7 days")
            case .month: String(localized: "No sits in the last 30 days.", comment: "Stats, with no sits to show: none in the period chosen, the last 30 days")
            case .year: String(localized: "No sits in the last year.", comment: "Stats, with no sits to show: none in the period chosen, the last 365 days")
            }
        }
        let practice = mode.titleInSentence
        return switch period {
        case .all: String(localized: "Sits of \(practice) will show here once you've sat.", comment: "Stats, with no sits to show: no sit of this practice kept yet; the practice as named mid-sentence, 'body scan'")
        case .week: String(localized: "No sits of \(practice) in the last 7 days.", comment: "Stats, with no sits to show: none in the period chosen, the last 7 days; the practice as named mid-sentence, 'body scan'")
        case .month: String(localized: "No sits of \(practice) in the last 30 days.", comment: "Stats, with no sits to show: none in the period chosen, the last 30 days; the practice as named mid-sentence, 'body scan'")
        case .year: String(localized: "No sits of \(practice) in the last year.", comment: "Stats, with no sits to show: none in the period chosen, the last 365 days; the practice as named mid-sentence, 'body scan'")
        }
    }

    private var practiceMenu: some View {
        Menu {
            Picker("Practice", selection: $mode) {
                Label { Text("All practice", comment: "The tree of every practice together, as a title or a choice") } icon: { PracticeMark.image(nil) }.tag(SessionMode?.none)
                ForEach(practiceSet.ordered) { mode in
                    Label { Text(mode.title) } icon: { PracticeMark.image(mode) }.tag(SessionMode?.some(mode))
                }
            }
        } label: {
            Label("Practice", systemImage: "line.3.horizontal.decrease.circle")
        }
        .accessibilityHint("Shows the numbers for one practice, or for all of them.")
    }

    // MARK: Overview

    private func overview(_ stats: SitStats) -> some View {
        VStack(spacing: 6) {
            Text(Format.practiceTime(minutes: stats.minutes))
                .font(.serif(.title, weight: .light))
                .contentTransition(.numericText())
                .multilineTextAlignment(.center)
            Text("Sat on \(Format.number(stats.daysSat)) of \(Format.count(stats.daysInPeriod, .day))")
                .font(.sans(.title3))
            Text("\(Format.count(stats.sits, .sit)) · \(Format.count(stats.returns, .return))")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    private func tiles(_ stats: SitStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                StatTile(title: "Average sit", value: Format.sitLength(seconds: stats.averageMinutes * 60))
                StatTile(title: "Longest sit", value: Format.sitLength(seconds: stats.longestSeconds))
                StatTile(title: "Returns per 10 min", value: stats.returnsPerTenMinutes.formatted(.number.precision(.fractionLength(1))))
                StatTile(title: "Reached the bell", value: stats.completedShare.formatted(.percent.precision(.fractionLength(0))))
                if stats.extraMinutes >= 1 {
                    StatTile(title: "After the bell", value: Format.practiceTime(minutes: stats.extraMinutes))
                } else {
                    StatTile(title: "Pauses", value: Format.number(stats.pauses))
                }
                StatTile(title: "Streak, now · longest",
                         value: "\(Format.number(stats.currentStreak)) · \(Format.count(stats.longestStreak, .day))")
            }
            Text("Returns aren't a score. They count the moments you noticed a drift, and more or fewer is neither better nor worse.")
                .font(.sans(.footnote))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Feelings

    /// The meditator's own ratings, before and after: how much a sit tends to shift how they feel.
    private func feelings(_ stats: SitStats) -> some View {
        let rated = stats.byMode.filter { $0.mood.sits > 0 }
        return section("How you felt") {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Mood.change(stats.mood.averageChange))
                        .font(.sans(.title2, weight: .medium))
                        .monospacedDigit()
                    Text(feelingsLine(stats.mood))
                        .font(.sans(.subheadline))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Palette.surface))
                .accessibilityElement(children: .combine)
                if mode == nil && rated.count > 1 {
                    ForEach(rated) { share in
                        HStack {
                            Circle().fill(Wood.swatch(for: share.mode)).frame(width: 10, height: 10)
                            Text(share.mode.title)
                            Spacer()
                            Text("\(Mood.change(share.mood.averageChange)) · \(Format.count(share.mood.sits, .sit))")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .font(.sans(.subheadline))
                        .accessibilityElement(children: .combine)
                    }
                }
                Text("The average change from before a sit to after it, in steps of the seven from very unpleasant to very pleasant. Only sits rated both times count, and a handful says little: the average settles as they add up.")
                    .font(.sans(.footnote))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func feelingsLine(_ mood: MoodChange) -> String {
        let before = Mood.nearest(mood.averageBefore)
        let after = Mood.nearest(mood.averageAfter)
        let sits = Format.count(mood.sits, .sit)
        return before == after
            ? String(localized: "Around \(before.titleInSentence) before and after, over \(sits) rated before and after", comment: "Stats, How you felt: the usual mood before and after a sit, as named mid-sentence ('slightly pleasant'), and how many rated sits it rests on ('12 sits')")
            : String(localized: "From around \(before.titleInSentence) to \(after.titleInSentence), over \(sits) rated before and after", comment: "Stats, How you felt: the usual mood before and after a sit, as named mid-sentence ('slightly pleasant'), and how many rated sits it rests on ('12 sits')")
    }

    // MARK: Chart

    private func chart(_ stats: SitStats) -> some View {
        section(chartTitle(stats.bucketSize)) {
            Chart(stats.buckets) { bucket in
                ForEach(practiceSet.ordered) { mode in
                    if let minutes = bucket.minutes[mode], minutes > 0 {
                        BarMark(x: .value("Date", bucket.start, unit: stats.bucketSize.component),
                                y: .value("Minutes", unit(stats.bucketSize).scale(minutes)))
                            .foregroundStyle(by: .value("Practice", mode.title))
                    }
                }
            }
            .chartForegroundStyleScale(domain: practiceSet.ordered.map(\.title),
                                       range: practiceSet.ordered.map { Wood.swatch(for: $0) })
            .chartLegend(mode == nil && stats.byMode.count > 1 ? .visible : .hidden)
            .chartYAxisLabel(unit(stats.bucketSize).label)
            .chartXAxis { xAxis(stats.bucketSize) }
            .frame(height: 200)
        }
    }

    private func chartTitle(_ size: SitStats.BucketSize) -> LocalizedStringKey {
        switch size {
        case .day: "Each day"
        case .week: "Each week"
        case .month: "Each month"
        case .year: "Each year"
        }
    }

    /// Minutes for days and weeks, hours for months and years, so the axis stays readable.
    private func unit(_ size: SitStats.BucketSize) -> (label: String, scale: (Double) -> Double) {
        switch size {
        case .day, .week: (String(localized: "Minutes", comment: "Minutes, as a label: the stats chart's vertical axis, the custom length's dial, the Shortcuts parameter"), { $0 })
        case .month, .year: (String(localized: "Hours", comment: "Hours, as a label: the stats chart's vertical axis, the custom length's dial"), { $0 / 60 })
        }
    }

    @AxisContentBuilder
    private func xAxis(_ size: SitStats.BucketSize) -> some AxisContent {
        switch size {
        case .day where period == .week:
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
            }
        case .day, .week:
            AxisMarks(values: .automatic(desiredCount: 5)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        case .month:
            AxisMarks(values: .automatic(desiredCount: 6)) { _ in
                AxisGridLine()
                AxisValueLabel(format: .dateTime.month(.narrow), centered: true)
            }
        case .year:
            AxisMarks(values: .stride(by: .year)) { _ in
                AxisValueLabel(format: .dateTime.year(.twoDigits), centered: true)
            }
        }
    }

    // MARK: Breakdowns

    private func practices(_ stats: SitStats) -> some View {
        section("By practice") {
            VStack(spacing: 12) {
                ForEach(stats.byMode) { share in
                    ShareRow(label: share.mode.title, swatch: Wood.swatch(for: share.mode),
                             fraction: stats.minutes > 0 ? share.minutes / stats.minutes : 0,
                             detail: "\(Format.count(share.sits, .sit)) · \(Format.practiceTime(minutes: share.minutes))")
                }
            }
        }
    }

    private func dayParts(_ stats: SitStats) -> some View {
        section("When you sit") {
            VStack(spacing: 12) {
                ForEach(DayPart.allCases) { part in
                    let count = stats.byDayPart[part] ?? 0
                    ShareRow(label: part.title, swatch: nil,
                             fraction: Double(count) / Double(stats.sits),
                             detail: Format.count(count, .sit))
                }
            }
        }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.sans(.headline))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatTile: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.sans(.footnote))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.sans(.title3, weight: .medium))
                .monospacedDigit()
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.surface))
        .accessibilityElement(children: .combine)
    }
}

/// A label, a bar filled to its share, and the numbers behind it.
private struct ShareRow: View {
    let label: String
    let swatch: Color?
    let fraction: Double
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                Spacer()
                Text(detail)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .font(.sans(.subheadline))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.secondarySystemFill))
                    // A share is a record, so it's drawn in wood; moss is kept for what can be pressed.
                    Capsule().fill(swatch ?? Wood.swatch(for: nil))
                        .frame(width: max(0, proxy.size.width * fraction))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(detail), \(fraction.formatted(.percent.precision(.fractionLength(0))))")
    }
}

#Preview {
    StatsView(mode: nil).modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
