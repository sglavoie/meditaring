import SwiftUI

/// A year come round: the tree of all practice grows again from the pith out to the day it
/// turned a year older, playing the year's returns back as a tune as it goes, then the year's few lines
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

    /// The tree's slow growth: long enough for the year's tune to be heard as a tune, a little
    /// longer for more wood.
    private var growSeconds: Double { min(8, 6 + Double(tree.rings.count) * 0.02) }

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
            .fixedSize(horizontal: false, vertical: true)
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
                        // A longer line, once translated, wraps; the tree above gives up the room.
                        .fixedSize(horizontal: false, vertical: true)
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
                          preview: SharePreview(posterTitle, image: PracticeMark.image(nil, side: 60))) {
                    Label("Keep a print", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.woodQuiet)
                Button(action: onClose) {
                    Text("Carry on").frame(maxWidth: .infinity)
                }
                .buttonStyle(.wood)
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
        return String(localized: "\(year.start.formatted(style)) to \(last.formatted(style))", comment: "Home, a year's anniversary: the months it spans, 'March 2025 to March 2026'")
    }

    private var posterTitle: String { year.title }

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
        // The year's own tune as its wood grows again: a note for each stretch it was sat in,
        // higher where its sits held more returns, and a rest where it wasn't sat in at all.
        let step = growSeconds / Double(max(1, year.tune.count) + 1)
        for note in year.tune {
            try? await Task.sleep(for: .seconds(step))
            if let note { chime.play(note + 1) }
        }
        try? await Task.sleep(for: .seconds(step))
        chime.resolve()
        withAnimation(.easeInOut(duration: 2.2)) { settled = true }
        for line in 1...year.lines.count {
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.easeOut(duration: 0.9)) { shownLines = line }
        }
    }
}
