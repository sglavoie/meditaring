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

    var body: some View {
        let stats = stats
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    Picker("Period", selection: $period) {
                        ForEach(StatsPeriod.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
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
            .navigationTitle(mode?.title ?? "All practice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { practiceMenu }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var emptyMessage: String {
        let practice = mode.map { " of \($0.title.lowercased())" } ?? ""
        return period == .all ? "Sits\(practice) will show here once you've sat."
                              : "No sits\(practice) in the last \(period.title.lowercased())."
    }

    private var practiceMenu: some View {
        Menu {
            Picker("Practice", selection: $mode) {
                Label { Text("All practice") } icon: { PracticeMark.image(nil) }.tag(SessionMode?.none)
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
                .font(.title.weight(.light))
                .fontDesign(.serif)
                .contentTransition(.numericText())
                .multilineTextAlignment(.center)
            Text("Sat on \(Format.number(stats.daysSat)) of \(Format.count(stats.daysInPeriod, "day"))")
                .font(.title3)
            Text("\(Format.count(stats.sits, "sit")) · \(Format.count(stats.returns, "return"))")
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
                         value: "\(Format.number(stats.currentStreak)) · \(Format.count(stats.longestStreak, "day"))")
            }
            Text("Returns aren't a score. They count the moments you noticed a drift, and more or fewer is neither better nor worse.")
                .font(.footnote)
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
                        .font(.title2.weight(.medium))
                        .monospacedDigit()
                    Text(feelingsLine(stats.mood))
                        .font(.subheadline)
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
                            Text("\(Mood.change(share.mood.averageChange)) · \(Format.count(share.mood.sits, "sit"))")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .font(.subheadline)
                        .accessibilityElement(children: .combine)
                    }
                }
                Text("The average change from before a sit to after it, in steps of the seven from very unpleasant to very pleasant. Only sits rated both times count, and a handful says little: the average settles as they add up.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func feelingsLine(_ mood: MoodChange) -> String {
        let before = Mood.nearest(mood.averageBefore).title.lowercased()
        let after = Mood.nearest(mood.averageAfter).title.lowercased()
        let feeling = before == after ? "Around \(before) before and after" : "From around \(before) to \(after)"
        return "\(feeling), over \(Format.count(mood.sits, "sit")) rated before and after"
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

    private func chartTitle(_ size: SitStats.BucketSize) -> String {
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
        case .day, .week: ("Minutes", { $0 })
        case .month, .year: ("Hours", { $0 / 60 })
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
                             detail: "\(Format.count(share.sits, "sit")) · \(Format.practiceTime(minutes: share.minutes))")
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
                             detail: Format.count(count, "sit"))
                }
            }
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.medium))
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
            .font(.subheadline)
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
