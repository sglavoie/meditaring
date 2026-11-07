import SwiftUI

/// A year come round: the tree of all practice grows again from the pith out to the day it
/// turned a year older, a note sounding with each season it passes, then the year's few lines
/// come in one by one, and its print can be kept. Told once, on the day's first look after the
/// anniversary; after dark, under the lamp.
struct YearRingView: View {
    let year: YearOfRings
    /// The tree as it stood on the anniversary.
    let tree: TreeData
    let onClose: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var replayClock = 0.0
    @State private var shownLines = 0
    @State private var titled = false
    @State private var settled = false
    @State private var chime = ReturnChime()

    private let night = DayLight.isNight()

    /// The tree's slow growth: as long as a breath or two, longer for more wood.
    private var growSeconds: Double { min(6, 3.2 + Double(tree.rings.count) * 0.02) }

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 20)
            VStack(spacing: 8) {
                Text(year.title)
                    .font(.largeTitle.weight(.light))
                    .fontDesign(.serif)
                Text(span)
                    .font(.oldStyle(.callout))
                    .italic()
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .opacity(titled ? 1 : 0)
            .offset(y: titled ? 0 : 8)
            TreeRingView(rings: tree.rings, replayClock: replayClock, shape: .all, lifelike: true)
                .overlay { WoodSheen(rings: tree.rings, shape: .all, sunset: settled || reduceMotion ? 0 : 1, rising: true) }
                .background { LampPool() }
                .frame(maxWidth: 300, maxHeight: 300)
                .padding(.vertical, 12)
                .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.9), trigger: settled)
                .accessibilityHidden(true)
            VStack(spacing: 10) {
                ForEach(Array(year.lines.enumerated()), id: \.offset) { index, line in
                    Text(line)
                        .font(index == 0 ? .oldStyle(.title3) : .oldStyle(.body))
                        .foregroundStyle(index == 0 ? .primary : .secondary)
                        .opacity(index < shownLines ? 1 : 0)
                        .offset(y: index < shownLines ? 0 : 6)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 20)
            VStack(spacing: 14) {
                ShareLink(item: TreePosterFile(title: posterTitle, data: tree, shape: .all),
                          preview: SharePreview(posterTitle, image: Image(systemName: "tree"))) {
                    Label("Keep a print", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                Button(action: onClose) {
                    Text("Carry on").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .opacity(settled || reduceMotion ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, night ? .dark : colorScheme)
        .background((night ? Palette.lamplight : Palette.background).ignoresSafeArea())
        .statusBarHidden(night)
        .task { await unfold() }
    }

    /// "March 2025 to March 2026".
    private var span: String {
        let style = Date.FormatStyle.dateTime.month(.wide).year()
        let last = Calendar.current.date(byAdding: .day, value: -1, to: year.end) ?? year.end
        return "\(year.start.formatted(style)) to \(last.formatted(style))"
    }

    private var posterTitle: String { year.title.prefix(1).uppercased() + year.title.dropFirst() }

    /// The title, then the tree growing again with a note for each season it grows through,
    /// then home to C as the light comes up, then the lines one by one.
    private func unfold() async {
        guard !reduceMotion else {
            titled = true
            replayClock = 1
            settled = true
            shownLines = year.lines.count
            return
        }
        chime.prepare()
        withAnimation(.easeOut(duration: 1.2)) { titled = true }
        try? await Task.sleep(for: .seconds(1))
        withAnimation(.easeInOut(duration: growSeconds)) { replayClock = 1 }
        // One note for each season the year grew through: four steps up the scale.
        let seasons = 4
        for season in 1...seasons {
            try? await Task.sleep(for: .seconds(growSeconds / Double(seasons + 1)))
            chime.play(season * 2 - 1)
        }
        try? await Task.sleep(for: .seconds(growSeconds / Double(seasons + 1)))
        chime.resolve()
        withAnimation(.easeInOut(duration: 2.2)) { settled = true }
        for line in 1...year.lines.count {
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.easeOut(duration: 0.9)) { shownLines = line }
        }
    }
}
