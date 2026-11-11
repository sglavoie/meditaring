import SwiftUI

/// Explains one mode when given one, followed by what every mode shares.
/// Without a mode it explains the global tree and the shared practice.
///
/// Set as a page to read rather than a form: the serif at a comfortable measure, each part under a
/// small spaced heading, as the rest of the app reads like one book.
struct GuideView: View {
    var mode: SessionMode?
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage("homePage") private var homePage = SessionMode.default.rawValue
    @State private var showingIntro = false
    /// Whether the title has scrolled up out of the page, so the bar shows it.
    @State private var titleInBar = false

    /// Where a return goes back to, which depends on what the practice rests on.
    private var returnTo: String {
        switch mode {
        case .bodyScan: String(localized: "to the part of the body you were feeling", comment: "Guide, The practice: where a return goes back to, following 'return' in 'Then tap anywhere on the screen and return %@.', for Body scan")
        case .lovingKindness: String(localized: "to the wish and the person you were offering it to", comment: "Guide, The practice: where a return goes back to, following 'return' in 'Then tap anywhere on the screen and return %@.', for Loving-kindness")
        case .openAwareness: String(localized: "to simply being aware", comment: "Guide, The practice: where a return goes back to, following 'return' in 'Then tap anywhere on the screen and return %@.', for Open awareness")
        case .natural, .cyclicSigh, .box: String(localized: "to the breath", comment: "Guide, The practice: where a return goes back to, following 'return' in 'Then tap anywhere on the screen and return %@.', for the breath practices")
        case nil: String(localized: "to what the practice rests on: the breath, the body, a wish, or simply awareness", comment: "Guide, The practice: where a return goes back to, following 'return' in 'Then tap anywhere on the screen and return %@.', for the tree of all practice")
        }
    }

    private var breathCueNote: Text {
        Text(BreathSets.bundled.isAvailable
             ? "In this practice's settings, the tones can give way to a person breathing calmly in time with you, with quiet holds, or to taps alone, so the breath is felt rather than heard."
             : "In this practice's settings, the tones can give way to taps alone, so the breath is felt rather than heard.")
    }

    private var title: String {
        mode?.title ?? String(localized: "How it works", comment: "Guide: its title on the tree of all practice, and the tree menu's button that opens it there")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                // The large title, set in the page so a long one wraps; the bar takes it up once
                // it has scrolled away, as a large title does.
                Text(title)
                    .font(Font(Typography.serif(.largeTitle, weight: .regular)))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, -20)
                switch mode {
                case .natural:
                    GuideSection("The breath") {
                        Text("Don't control the breath. Let it be fast or slow, deep or shallow, and simply feel it: the air at the nostrils, or the rise and fall of the belly.")
                        Text("Whatever comes with it, an itch, a worry, restlessness, can be there too. You don't have to fix it or push it away.")
                        Text("There are no cues to follow. The sit is quiet, and a bell rings when the time is up. If you like, a soft voice can say \u{201C}let it be\u{201D} once, halfway through; turn it on in this practice's settings.")
                    }
                case .cyclicSigh:
                    GuideSection("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Take a second, shorter sip of air to fill up (brief high tone).", systemImage: "plus")
                        Label("Breathe out slowly through the mouth, longer than the inhale (falling tone).", systemImage: "arrow.down")
                    }
                    GuideSection("Pacing") {
                        Text("Each breath takes \(sighTiming.cycle) seconds: \(sighTiming.inhale) in, \(SighTiming.topUp) more in, \(sighTiming.exhale) out. Change it from the line above the lengths, which opens this practice's settings. A sit rounds up to a whole breath, so it never ends partway through an exhale.")
                        Text("A few minutes of sighing is enough. Over the last minute or so the tones grow softer and fade away before the bell, so the breath can go back to its own pace; let it.")
                        breathCueNote
                    }
                case .box:
                    GuideSection("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Hold with full lungs, relaxed, not straining (soft high hum).", systemImage: "pause")
                        Label("Breathe out slowly (falling tone).", systemImage: "arrow.down")
                        Label("Rest with empty lungs (soft low hum).", systemImage: "pause")
                    }
                    GuideSection("Timing") {
                        Text("Your box is \(boxTiming.inhale) s in, \(boxTiming.holdIn) s hold, \(boxTiming.exhale) s out, \(boxTiming.holdOut) s hold. Change it from the line above the lengths, which opens this practice's settings. A hold set to 0 is skipped.")
                        Text("If a hold feels like a struggle, shorten it. The breath should stay easy.")
                        Text("Over the last minute or so the cues grow softer and fade away before the bell, so the breath can go back to its own pace; let it.")
                        breathCueNote
                    }
                case .bodyScan:
                    GuideSection("The scan") {
                        Text("Attention moves slowly up through the body, from the feet to the top of the head, then rests with the whole body until the bell.")
                        Text("At each part, simply feel what's there: warmth, pressure, tingling, or nothing much at all. Nothing needs to change, discomfort included: let each part be as it is.")
                    }
                    GuideSection("Cues") {
                        Text("A soft tone and two gentle taps mark each move, and a quiet voice names the next part: \u{201C}feet\u{201D}, \u{201C}lower legs\u{201D}, and so on. The tone rises a little each time, so you can tell where you are even with the voice turned off in this practice's settings.")
                        Text("The \(SessionMode.bodyScan.focuses.count) parts share the sit equally, so a longer sit gives each more time.")
                    }
                    GuideSection("The parts, in order") {
                        OrderedList(items: SessionMode.bodyScan.listedFocuses)
                    }
                case .lovingKindness:
                    GuideSection("The wishes") {
                        Text("Silently offer good wishes to one person at a time, in a widening circle. You might use: may you be safe, may you be well, may you be at ease. Your own words are fine if others feel truer.")
                        Text("Warm feelings don't have to come. Offering the wish is the practice, whatever you feel.")
                    }
                    GuideSection("The circle, in order") {
                        OrderedList(items: SessionMode.lovingKindness.listedFocuses)
                    }
                    GuideSection("Cues") {
                        Text("A soft tone and two gentle taps mark each move to the next person, and a quiet voice names who comes next. Each gets an equal share of the sit. The voice can be turned off in this practice's settings.")
                        Text("For someone difficult, start with a person who is only mildly so, not the hardest person in your life.")
                    }
                case .openAwareness:
                    GuideSection("Awareness") {
                        Text("There's no anchor. Let sounds, sensations, thoughts and feelings come and go, noticing each one without holding on or pushing it away.")
                        Text("A soft tone and a quiet \u{201C}open awareness\u{201D} open the sit once you've settled, and the bell closes it. There are no other cues, unless you ask for a soft \u{201C}let it be\u{201D} halfway through. Both are in this practice's settings.")
                        Text("If it feels too open, rest with the breath for a few moments, then widen again.")
                    }
                case nil:
                    GuideSection("Your trees") {
                        Text("Every practice grows its own tree, and every sit also grows this one, which holds them all. Swipe to see each practice and begin a sit from it.")
                    }
                    GuideSection("The introduction") {
                        Text("A short walk through a sit, where you can try a return, and the starting plan: five minutes a day for the first week, then a little longer each week.")
                        Button("Show the introduction", systemImage: "hand.wave") { showingIntro = true }
                            .buttonStyle(.woodQuietSmall)
                    }
                }
                GuideSection("The practice") {
                    Text("Your mind will wander. That's expected. When you notice, let whatever you find be there for a moment, a thought, an ache, restlessness, without fixing it or pushing it away. Then tap anywhere on the screen and return \(returnTo). You'll hear a soft chime, or feel a tap if the sit is silent.")
                    Text("The same goes for whatever you feel while you sit, pleasant or not. It doesn't have to change for the sit to go well.")
                    Text("Noticing is the skill being trained, so every return is a success, not a mistake.")
                }
                GuideSection("Eyes-free") {
                    Text("The screen stays awake during a sit. If the phone locks anyway, the session keeps going: press your AirPods stem or the Lock Screen play/pause button to mark a return.")
                    Text("Tap with two fingers to pause, for an interruption. The sit stops where it is; resume when you're ready, or end it there. A call, Siri or disconnected headphones pause it too, and each pause is kept with the sit.")
                }
                GuideSection("Take care") {
                    if mode == .cyclicSigh || mode == .box {
                        Text("If you feel lightheaded, dizzy or tingly, stop following the cues and breathe normally until it passes.")
                    }
                    if mode == .box {
                        Text("If you're pregnant, or have a heart, lung or anxiety condition, keep holds short or set them to 0.")
                    }
                    if mode == .bodyScan {
                        Text("If a part of the body hurts or is hard to stay with, you can move on early, or rest with the breath or the whole body instead.")
                    }
                    if mode == .lovingKindness {
                        Text("If someone brings up strong pain, return to someone easier, or to yourself, until the next tone.")
                    }
                    Text("You can open your eyes, pause or end a sit at any time.")
                    Text("Sitting quietly sometimes stirs up difficult feelings. If they stay with you after a sit, take a break from practice and talk to someone you trust or a health professional.")
                }
                GuideSection("Rings") {
                    Text("Each recent sit adds a ring to the pale outer wood. Longer sits make wider rings, and each return leaves a small mark.")
                    Text("After four weeks, sits settle into the darker heartwood at the centre: a ring for each month of this year and last, and a ring for each year before. Their returns show as speckles. Old practice is gathered up, never lost.")
                    Text("Each practice is its own wood, so the tree of all practice shows which one grew each ring. A month of mixed practice is split into a slice per practice. Breaks leave a thin dark line there; a practice's own tree skips them, since nobody does every practice every day.")
                    Text("Tap a practice under the tree of all practice, or a timing under a practice's own tree, to bring those rings forward and see their totals. Tap it again to see every ring.")
                }
                }
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .background(Palette.background.ignoresSafeArea())
            .fullScreenCover(isPresented: $showingIntro) {
                IntroView(planUnderWay: planStarted > 0) { startsPlan in
                    if startsPlan {
                        planStarted = Date.now.timeIntervalSince1970
                        homePage = TreeScope.all.storageKey
                    }
                    showingIntro = false
                    if startsPlan { dismiss() }
                }
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 44 } action: { _, past in
                withAnimation(.easeInOut(duration: 0.2)) { titleInBar = past }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(Font(Typography.serif(.headline, weight: .semibold)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .opacity(titleInBar ? 1 : 0)
                        .accessibilityHidden(!titleInBar)
                }
                ToolbarItem { Button("Done") { dismiss() } }
            }
        }
    }
}



/// One part of a guide: a small spaced heading, then its paragraphs in the serif.
private struct GuideSection<Content: View>: View {
    let title: LocalizedStringKey
    let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .textCase(.uppercase)
                .tracking(1.4)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
                .font(.body)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .fontDesign(.serif)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A sequence the practice follows, numbered in old-style figures as a book would.
private struct OrderedList: View {
    let items: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(index + 1)")
                        .font(.oldStyle(.body))
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 18, alignment: .trailing)
                    Text(item)
                }
            }
        }
    }
}
