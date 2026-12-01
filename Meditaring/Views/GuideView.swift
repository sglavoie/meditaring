import SwiftUI

/// The guide, as a sheet. Given a mode it explains that practice alone and ends with a way into
/// How it works, which holds what every practice shares; without a mode it opens on How it works.
struct GuideView: View {
    var mode: SessionMode?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            GuidePage(mode: mode) { dismiss() }
        }
    }
}

/// One page of the guide: one practice, or How it works when `mode` is nil.
///
/// Set as a page to read rather than a form: the serif at a comfortable measure, each part under a
/// small spaced heading, as the rest of the app reads like one book.
private struct GuidePage: View {
    var mode: SessionMode?
    /// Closes the whole sheet. A page pushed onto the stack can't use `dismiss`, which only pops it.
    var close: () -> Void
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage("homePage") private var homePage = SessionMode.default.rawValue
    @State private var showingIntro = false
    /// Whether the title has scrolled up out of the page, so the bar shows it.
    @State private var titleInBar = false

    static var howItWorks: String {
        String(localized: "How it works", comment: "Guide: its title on the tree of all practice, and the tree menu's button that opens it there")
    }

    private var title: String { mode?.title ?? Self.howItWorks }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 36) {
                // The large title, set in the page so a long one wraps; the bar takes it up once
                // it has scrolled away, as a large title does.
                Text(title)
                    .font(.serif(.largeTitle))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, -20)
                if let mode {
                    practice(mode)
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Pausing, the Lock Screen, rings and taking care are in How it works.", comment: "Guide, the end of a practice's page: what the shared page holds, above the button that opens it")
                            .font(.serif(.body).italic())
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        NavigationLink {
                            GuidePage(mode: nil, close: close)
                        } label: {
                            Label(Self.howItWorks, systemImage: "book")
                        }
                        .buttonStyle(.woodQuietSmall)
                    }
                } else {
                    howItWorks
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
                if startsPlan { close() }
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
                    .font(.serif(.headline))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .opacity(titleInBar ? 1 : 0)
                    .accessibilityHidden(!titleInBar)
            }
            ToolbarItem { Button("Done") { close() } }
        }
    }

    // MARK: - How it works

    @ViewBuilder private var howItWorks: some View {
        GuideSection("Your trees") {
            Text("Every practice grows its own tree, and every sit also grows this one, which holds them all. Swipe to see each practice and begin a sit from it.")
        }
        GuideSection("The introduction") {
            Text("A short walk through a sit, where you can try a return, and the starting plan: five minutes a day for the first week, then a little longer each week.")
            Button("Show the introduction", systemImage: "hand.wave") { showingIntro = true }
                .buttonStyle(.woodQuietSmall)
        }
        GuideSection("Coming back") {
            if Hardware.isMac {
                Text("Your mind will wander. That's expected. When you notice, let whatever you find be there for a moment, a thought, an ache, restlessness, without fixing it or pushing it away. Then click anywhere on the screen, or press Space, and return to what the practice rests on. You'll hear a soft chime.", comment: "Guide, Coming back, on a Mac")
            } else {
                Text("Your mind will wander. That's expected. When you notice, let whatever you find be there for a moment, a thought, an ache, restlessness, without fixing it or pushing it away. Then tap anywhere on the screen and return to what the practice rests on. You'll hear a soft chime, or feel a tap if the sit is silent.")
            }
            Text("The same goes for whatever you feel while you sit, pleasant or not. It doesn't have to change for the sit to go well.")
            Text("Noticing is the skill being trained, so every return is a success, not a mistake. Each practice's own guide says what drifting tends to look like there.")
        }
        GuideSection("Eyes-free") {
            if Hardware.isMac {
                Text("The screen stays awake during a sit. Press your AirPods stem or the play/pause button on your headphones to mark a return.", comment: "Guide, Eyes-free, on a Mac")
                Text("Press Esc, or right-click, to pause, for an interruption. The sit stops where it is; resume when you're ready, or end it there. Disconnected headphones pause it too, and each pause is kept with the sit.", comment: "Guide, Eyes-free, on a Mac: pausing")
            } else {
                Text("The screen stays awake during a sit. If the phone locks anyway, the session keeps going: press your AirPods stem or the Lock Screen play/pause button to mark a return.")
                Text("Tap with two fingers to pause, for an interruption. The sit stops where it is; resume when you're ready, or end it there. A call, Siri or disconnected headphones pause it too, and each pause is kept with the sit.")
            }
        }
        GuideSection("Gestures") {
            ForEach(SitGestures.duringSit + SitGestures.afterSit + SitGestures.keyboard) { SitGestureRow(gesture: $0) }
            if Hardware.isMac {
                Text("Command-Delete pauses the sit and asks before discarding it, so a stray press loses nothing. A discarded sit leaves no ring. Settings has this list too, under Gestures.", comment: "Guide, Gestures, on a Mac: under the list, about discarding and where else the list is")
            } else {
                Text("To discard a sit that shouldn't count, pause it and choose Discard sit. It asks first, so nothing is lost by accident, and a discarded sit leaves no ring. Settings has this list too, under Gestures.", comment: "Guide, Gestures: under the list, about discarding from the paused screen and where else the list is")
            }
        }
        GuideSection("Take care") {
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

    // MARK: - Each practice

    /// A practice's page: how it goes, why it exists, what drifting looks like in it, and what
    /// helps when it's hard. The headings are the same on every page; what's under them isn't.
    @ViewBuilder private func practice(_ mode: SessionMode) -> some View {
        switch mode {
        case .natural: naturalBreath
        case .cyclicSigh: cyclicSigh
        case .box: boxBreathing
        case .bodyScan: bodyScan
        case .lovingKindness: lovingKindness
        case .openAwareness: openAwareness
        }
    }

    @ViewBuilder private var naturalBreath: some View {
        GuideSection("The breath") {
            Text("Don't control the breath. Let it be fast or slow, deep or shallow, and feel it where it's clearest: the air at the nostrils, or the belly rising and falling.")
            Text("The sit is quiet, and a bell rings when the time is up. In this practice's settings, a soft voice can say \u{201C}let it be\u{201D} once, halfway through.")
        }
        GuideSection("Counting") {
            Text("To give the mind a little more to hold, count the breaths: one, two, up to ten, then start again at one. If you lose count or go past ten, you've drifted. That's fine: begin again at one.")
            Text("Turn on Count breaths in this practice's settings, and set each breath close to your own. A soft bell can ring at each count, low at one and climbing to ten, so you know where you are with your eyes closed. Taps can mark it too, with the bells or in their place: a firm one at one and a soft one at the others, so the count can be followed by touch. Over the last minute or so the count fades away before the closing bell, so the breath is yours again.")
        }
        GuideSection("Why this practice") {
            Text("Resting attention on the breath is one of the oldest meditations there is. The Buddha taught it as \u{0101}n\u{0101}p\u{0101}nasati, mindfulness of breathing, and most traditions still begin here.")
            Text("The breath goes wherever you go, so there's always something to come back to.")
            Text("Counting breaths to ten is how Zen and Theravada teachers often start beginners. It makes drifting easy to notice: the count is lost.")
            Text("Vipassana courses in the tradition of S. N. Goenka spend their first days here, with the breath felt at the nostrils, before turning to the body.")
        }
        GuideSection("When you drift") {
            Text("One moment you're feeling the breath, the next you're halfway through planning tomorrow. Noticing that is the practice. Let the thought be there a moment, then tap the screen and feel the next breath.")
        }
        GuideSection("When it's hard") {
            Text("Watching the breath can make it stiff, as if there were a right way to breathe. If that happens, feel it somewhere quieter, like the belly, and let it breathe itself.")
            Text("Whatever else comes, an itch, a worry, restlessness, can be there too. Nothing has to be fixed or pushed away for the sit to go well.")
            Text("If sleepiness comes, sitting a little taller or letting some light in through half-open eyes often helps.")
        }
        mettaCloseSection
    }

    /// How a sit can close with good wishes, for the practices that offer it.
    @ViewBuilder private var mettaCloseSection: some View {
        GuideSection("Closing with mettā") {
            // The words quoted are `MettaClose.wish`, the voice's line: keep them in step.
            Text("In this practice's settings, the last one to three minutes can turn to good wishes for all beings, as Vipassana courses end each sit. A soft bell marks the turn, and a quiet voice can say \u{201C}may all beings be well\u{201D}. Offer the wish silently, in whatever words feel true.")
        }
    }

    @ViewBuilder private var cyclicSigh: some View {
        GuideSection("The breath") {
            Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
            Label("Take a second, shorter sip of air to fill up (brief high tone).", systemImage: "plus")
            Label("Breathe out slowly through the mouth, longer than the inhale (falling tone).", systemImage: "arrow.down")
        }
        GuideSection("Pacing") {
            if sighTiming == SighTiming() {
                Text("Each breath takes \(sighTiming.cycle) seconds by default: \(sighTiming.inhale) in, \(SighTiming.topUp) more in, \(sighTiming.exhale) out. A sit rounds up to a whole breath, so it never ends partway through an out-breath. Over the last minute or so the tones soften and fade before the bell, so the breath can find its own pace again.", comment: "Guide, Cyclic sigh, Pacing, while the counts are the app's own: the whole breath in seconds, then in, the top-up sip, and out")
            } else {
                Text("Each breath takes \(sighTiming.cycle) seconds: \(sighTiming.inhale) in, \(SighTiming.topUp) more in, \(sighTiming.exhale) out. A sit rounds up to a whole breath, so it never ends partway through an out-breath. Over the last minute or so the tones soften and fade before the bell, so the breath can find its own pace again.", comment: "Guide, Cyclic sigh, Pacing, once the meditator has changed the counts: the whole breath in seconds, then in, the top-up sip, and out")
            }
            Text(BreathSets.bundled.isAvailable
                 ? "The line above the lengths opens this practice's settings, where you can change the counts, set how the tones sound, or swap them for a person breathing calmly in time with you, or for taps alone."
                 : "The line above the lengths opens this practice's settings, where you can change the counts, set how the tones sound, or swap them for taps alone.")
        }
        GuideSection("Why this practice") {
            Text("Your body already does this on its own. Every few minutes, without your noticing, you sigh: a breath in, a second sip on top, a long breath out. Babies do it, sleepers do it, and so do most mammals.")
            Text("Cyclic sighing repeats that sigh slowly, on purpose. Researchers at Stanford studied it in 2023, alongside box breathing and mindfulness meditation.")
        }
        GuideSection("When you drift") {
            Text("With tones to follow, drift is quiet: the breathing carries on while the mind wanders off. When you notice you've been sighing on autopilot, tap the screen and meet the next tone with your attention.")
        }
        GuideSection("When it's hard") {
            Text("If you feel lightheaded, dizzy or tingly, stop following the tones and breathe normally until it passes.")
            Text("If the second sip feels like too much, make it smaller. It only tops up a breath that's already nearly full.")
            Text("If the out-breath runs out before its tone ends, breathe out more slowly, or set a shorter out-breath.")
            Text("A few minutes is plenty. There's no need to choose a long sit.")
        }
    }

    @ViewBuilder private var boxBreathing: some View {
        GuideSection("The breath") {
            Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
            Label("Hold with full lungs, relaxed, not straining (soft high hum).", systemImage: "pause")
            Label("Breathe out slowly (falling tone).", systemImage: "arrow.down")
            Label("Rest with empty lungs (soft low hum).", systemImage: "pause")
        }
        GuideSection("Timing") {
            Text("Your box is \(boxTiming.inhale) s in, \(boxTiming.holdIn) s hold, \(boxTiming.exhale) s out, \(boxTiming.holdOut) s hold. A hold set to 0 is skipped. Over the last minute or so the cues soften and fade before the bell, so the breath can find its own pace again.", comment: "Guide, Box breathing, Timing: the meditator's own counts, in, hold, out, hold")
            Text(BreathSets.bundled.isAvailable
                 ? "The line above the lengths opens this practice's settings, where you can change the counts, set how the tones sound, or swap them for a person breathing calmly in time with you, with quiet holds, or for taps alone."
                 : "The line above the lengths opens this practice's settings, where you can change the counts, set how the tones sound, or swap them for taps alone.")
            Text("Presets there set all four counts at once: Box, 4 in, 4 hold, 4 out, 4 hold; Resonance, 5 in and 5 out with no holds; and 4-7-8, 4 in, 7 hold, 8 out.")
        }
        GuideSection("Why this practice") {
            Text("Box breathing is a plain, even count: four sides, four equal parts. It's taught to soldiers and first responders, who need something simple to hold on to when things get loud.")
            Text("Resonance breathing slows the breath to about six a minute, with no holds. It's the pace slow-breathing research studies most often.")
            Text("The 4-7-8 breath, a long hold and a longer breath out, is often taught for winding down before sleep.")
            Text("The holds come from yoga's breathing practice, pranayama, where a pause with full or empty lungs has a name of its own: kumbhaka.")
        }
        GuideSection("When you drift") {
            Text("Drift here often shows up as a lost place: was that a hold, or the breath out? You don't need to work it out. Tap the screen and join at the next tone; it keeps the count for you.")
        }
        GuideSection("When it's hard") {
            Text("If a hold feels like a struggle, shorten it. The breath should stay easy.")
            Text("If you feel lightheaded, dizzy or tingly, stop following the cues and breathe normally until it passes.")
            Text("If you're pregnant, or have a heart, lung or anxiety condition, keep holds short or set them to 0.")
        }
    }

    @ViewBuilder private var bodyScan: some View {
        GuideSection("The scan") {
            Text("Attention moves slowly up through the body, from the feet to the top of the head, then rests with the whole body until the bell. At each part, feel what's there: warmth, pressure, tingling, or nothing much at all. Nothing needs to change.")
            Text("Watch how each sensation changes: it comes, shifts and passes, even the ones that seem to stay. You don't need to hold on to the pleasant ones or push the others away.")
            Text("In this practice's settings, the scan can go down from the head instead, or sweep from the head to the feet and back again, over and over, until the last minute or so rests with the whole body.")
        }
        GuideSection("Cues") {
            Text("A soft bell and two gentle taps mark each move. The bell rises a little each time, low at the feet and highest at the end, so you know where you are with your eyes closed. Going down, the bells fall instead.")
            Text("In sweeps, only the turns are marked: a high bell as each sweep leaves the head, a low one as it leaves the feet, and one between them for the whole body. Sweeps set their own pace, so they can be open-ended.")
            Text("You choose how many parts the scan moves through, from \(FocusParts.range.lowerBound) to \(FocusParts.range.upperBound), in this practice's settings. With fewer, take in more of the body at each. The parts share the sit equally, so a longer sit gives each more time.")
            Text("If you'd rather hear each part named, choose the voice instead. It names the \(SessionMode.bodyScan.focuses.count) parts below, \u{201C}feet\u{201D}, \u{201C}lower legs\u{201D}, and so on.")
        }
        GuideSection("The parts, in order") {
            OrderedList(items: SessionMode.bodyScan.listedFocuses)
        }
        GuideSection("Why this practice") {
            Text("The body scan comes from the Burmese vipassana tradition, where meditators sweep attention through the body part by part. Jon Kabat-Zinn made it the first practice of Mindfulness-Based Stress Reduction, which he began in 1979.")
            Text("In Burma, Sayagyi U Ba Khin taught it as sweeps from the head to the feet and back, and his student S. N. Goenka took it to ten-day courses around the world. Vipassana means insight: seeing, sensation by sensation, that everything in the body changes. The Pali word for that changing is anicca.")
            Text("For many people a foot or a hand is easier to find than the breath, so the body scan is often where they start.")
        }
        GuideSection("When you drift") {
            Text("You might arrive at the knees and find you missed the lower legs entirely. There's no going back to catch up. Tap the screen and feel whichever part the scan has reached.")
        }
        GuideSection("When it's hard") {
            Text("Sleepiness is common in a body scan. Sitting up, or opening the eyes a little, helps.")
            Text("A part with nothing to feel is fine. \u{201C}Nothing much\u{201D} is what's there, and noticing it counts.")
            Text("If a part hurts or is hard to stay with, move on early, or rest with the breath or the whole body instead.")
            Text("If sweeps feel rushed, give each one more minutes. If a sweep comes to a part you can't feel, move on with it: the next sweep comes back.")
        }
        mettaCloseSection
    }

    @ViewBuilder private var lovingKindness: some View {
        GuideSection("The wishes") {
            Text("Silently offer good wishes to one person at a time, in a widening circle. You might use: may you be safe, may you be well, may you be at ease. Your own words are fine if others feel truer.")
        }
        GuideSection("The circle, in order") {
            OrderedList(items: SessionMode.lovingKindness.listedFocuses)
        }
        GuideSection("Cues") {
            Text("Each person gets an equal share of the sit. When it's time to widen the circle, a soft bell and two taps say so. The bell rises a little with each person, low for yourself and highest for all beings, so you can follow the circle with your eyes closed.")
            Text("In this practice's settings you can hear each person's bell before you sit, or choose a quiet voice that names who comes next instead.")
        }
        GuideSection("Why this practice") {
            Text("Loving-kindness, mett\u{0101} in Pali, is one of the oldest practices in Buddhism. The circle it follows here, from yourself out to all beings, was set down about 1,500 years ago in a meditation manual called the Visuddhimagga.")
            Text("It trains a direction of the heart rather than a feeling. Warm feelings don't have to come: offering the wish is the practice.")
        }
        GuideSection("When you drift") {
            Text("The wish can quietly turn into a story about the person: what they said, what you'd say back. When you notice, tap the screen and offer the wish once more, to whoever the circle has reached.")
        }
        GuideSection("When it's hard") {
            Text("Wishing yourself well can feel awkward or hollow, and for many people it's the hardest part. It can help to picture yourself as a child, or as a good friend sees you.")
            Text("For someone you barely know, anyone will do: a neighbour, the person who sold you a coffee.")
            Text("For someone difficult, start with a person who is only mildly so, not the hardest person in your life. If anyone brings up strong pain, go back to someone easier, or to yourself, until the next tone.")
        }
    }

    @ViewBuilder private var openAwareness: some View {
        GuideSection("Awareness") {
            Text("There's no anchor. Sounds, sensations, thoughts and feelings come and go; notice each one without holding on or pushing it away.")
            Text("A soft tone and a quiet \u{201C}open awareness\u{201D} open the sit once you've settled, and the bell closes it. Nothing else sounds, unless you ask for a soft \u{201C}let it be\u{201D} halfway through. Both are in this practice's settings.")
        }
        GuideSection("Why this practice") {
            Text("Zen calls it shikantaza, just sitting. The teacher Jiddu Krishnamurti called it choiceless awareness, and Tibetan traditions teach their own forms of it.")
            Text("It's often taken up after some time with an anchor, once attention can settle without one.")
        }
        GuideSection("When you drift") {
            Text("Drifting looks different here, since there's nothing to leave. It's more like being caught: one thought pulls you in, and the wide view narrows to it. When you notice, tap the screen and open out again. The thought can stay, as one more thing you're aware of.")
        }
        GuideSection("When it's hard") {
            Text("If it feels too open, or you find yourself lost in thought for long stretches, rest with the breath for a few moments, then widen again.")
            Text("If it seems like nothing is happening, that can be noticed too. It's one more thing that arises.")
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
                .font(.serif(.footnote, weight: .semibold))
                .textCase(.uppercase)
                .tracking(1.4)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            content
                .font(.serif(.body))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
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
                        .oldStyleFont(.body)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 18, alignment: .trailing)
                    Text(item)
                }
            }
        }
    }
}
