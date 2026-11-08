import SwiftUI

/// Explains one mode when given one, followed by what every mode shares.
/// Without a mode it explains the global tree and the shared practice.
struct GuideView: View {
    var mode: SessionMode?
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage("homePage") private var homePage = SessionMode.default.rawValue
    @State private var showingIntro = false

    /// Where a return goes back to, which depends on what the practice rests on.
    private var returnTo: String {
        switch mode {
        case .bodyScan: "to the part of the body you were feeling"
        case .lovingKindness: "to the wish and the person you were offering it to"
        case .openAwareness: "to simply being aware"
        case .natural, .cyclicSigh, .box: "to the breath"
        case nil: "to what the practice rests on: the breath, the body, a wish, or simply awareness"
        }
    }

    private var breathCueNote: Text {
        Text(BreathSets.bundled.isAvailable
             ? "In this practice's settings, the tones can give way to a person breathing calmly in time with you, with quiet holds, or to taps alone, so the breath is felt rather than heard."
             : "In this practice's settings, the tones can give way to taps alone, so the breath is felt rather than heard.")
    }

    var body: some View {
        NavigationStack {
            PaletteList {
                switch mode {
                case .natural:
                    Section("The breath") {
                        Text("Don't control the breath. Let it be fast or slow, deep or shallow, and simply feel it: the air at the nostrils, or the rise and fall of the belly.")
                        Text("Whatever comes with it, an itch, a worry, restlessness, can be there too. You don't have to fix it or push it away.")
                        Text("There are no cues to follow. The sit is quiet, and a bell rings when the time is up. If you like, a soft voice can say \u{201C}let it be\u{201D} once, halfway through; turn it on in this practice's settings.")
                    }
                case .cyclicSigh:
                    Section("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Take a second, shorter sip of air to fill up (brief high tone).", systemImage: "plus")
                        Label("Breathe out slowly through the mouth, longer than the inhale (falling tone).", systemImage: "arrow.down")
                    }
                    Section("Pacing") {
                        Text("Each breath takes \(sighTiming.cycle) seconds: \(sighTiming.inhale) in, \(SighTiming.topUp) more in, \(sighTiming.exhale) out. Change it with the timing button above Begin. A sit rounds up to a whole breath, so it never ends partway through an exhale.")
                        Text("A few minutes of sighing is enough. When the bell rings, let the breath go back to its own pace.")
                        breathCueNote
                    }
                case .box:
                    Section("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Hold with full lungs, relaxed, not straining (soft high hum).", systemImage: "pause")
                        Label("Breathe out slowly (falling tone).", systemImage: "arrow.down")
                        Label("Rest with empty lungs (soft low hum).", systemImage: "pause")
                    }
                    Section("Timing") {
                        Text("Your box is \(boxTiming.inhale) s in, \(boxTiming.holdIn) s hold, \(boxTiming.exhale) s out, \(boxTiming.holdOut) s hold. Change it with the timing button above Begin. A hold set to 0 is skipped.")
                        Text("If a hold feels like a struggle, shorten it. The breath should stay easy.")
                        Text("When the bell rings, let the breath go back to its own pace.")
                        breathCueNote
                    }
                case .bodyScan:
                    Section("The scan") {
                        Text("Attention moves slowly up through the body, from the feet to the top of the head, then rests with the whole body until the bell.")
                        Text("At each part, simply feel what's there: warmth, pressure, tingling, or nothing much at all. Nothing needs to change, discomfort included: let each part be as it is.")
                    }
                    Section("Cues") {
                        Text("A soft tone and two gentle taps mark each move, and a quiet voice names the next part: \u{201C}feet\u{201D}, \u{201C}lower legs\u{201D}, and so on. The tone rises a little each time, so you can tell where you are even with the voice turned off in this practice's settings.")
                        Text("The \(SessionMode.bodyScan.focuses.count) parts share the sit equally, so a longer sit gives each more time.")
                    }
                    Section("The parts, in order") {
                        ForEach(SessionMode.bodyScan.focuses, id: \.self) { Text($0.capitalizedFirst) }
                    }
                case .lovingKindness:
                    Section("The wishes") {
                        Text("Silently offer good wishes to one person at a time, in a widening circle. You might use: may you be safe, may you be well, may you be at ease. Your own words are fine if others feel truer.")
                        Text("Warm feelings don't have to come. Offering the wish is the practice, whatever you feel.")
                    }
                    Section("The circle, in order") {
                        ForEach(SessionMode.lovingKindness.focuses, id: \.self) { Text($0.capitalizedFirst) }
                    }
                    Section("Cues") {
                        Text("A soft tone and two gentle taps mark each move to the next person, and a quiet voice names who comes next. Each gets an equal share of the sit. The voice can be turned off in this practice's settings.")
                        Text("For someone difficult, start with a person who is only mildly so, not the hardest person in your life.")
                    }
                case .openAwareness:
                    Section("Awareness") {
                        Text("There's no anchor. Let sounds, sensations, thoughts and feelings come and go, noticing each one without holding on or pushing it away.")
                        Text("A soft tone and a quiet \u{201C}open awareness\u{201D} open the sit once you've settled, and the bell closes it. There are no other cues, unless you ask for a soft \u{201C}let it be\u{201D} halfway through. Both are in this practice's settings.")
                        Text("If it feels too open, rest with the breath for a few moments, then widen again.")
                    }
                case nil:
                    Section("Your trees") {
                        Text("Every practice grows its own tree, and every sit also grows this one, which holds them all. Swipe to see each practice and begin a sit from it.")
                    }
                    Section {
                        Button("Show the introduction", systemImage: "hand.wave") { showingIntro = true }
                    } footer: {
                        Text("A short walk through a sit, where you can try a return, and the starting plan: five minutes a day for the first week, then a little longer each week.")
                    }
                }
                Section("The practice") {
                    Text("Your mind will wander. That's expected. When you notice, let whatever you find be there for a moment, a thought, an ache, restlessness, without fixing it or pushing it away. Then tap anywhere on the screen and return \(returnTo). You'll hear a soft chime, or feel a tap if the sit is silent.")
                    Text("The same goes for whatever you feel while you sit, pleasant or not. It doesn't have to change for the sit to go well.")
                    Text("Noticing is the skill being trained, so every return is a success, not a mistake.")
                }
                Section("Eyes-free") {
                    Text("The screen stays awake during a sit. If the phone locks anyway, the session keeps going: press your AirPods stem or the Lock Screen play/pause button to mark a return.")
                    Text("Tap with two fingers to pause, for an interruption. The sit stops where it is; resume when you're ready, or end it there. A call, Siri or disconnected headphones pause it too, and each pause is kept with the sit.")
                }
                Section("Take care") {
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
                Section("Rings") {
                    Text("Each recent sit adds a ring to the pale outer wood. Longer sits make wider rings, and each return leaves a small mark.")
                    Text("After four weeks, sits settle into the darker heartwood at the centre: a ring for each month of this year and last, and a ring for each year before. Their returns show as speckles. Old practice is gathered up, never lost.")
                    Text("Each practice is its own wood, so the tree of all practice shows which one grew each ring. A month of mixed practice is split into a slice per practice. Breaks leave a thin dark line there; a practice's own tree skips them, since nobody does every practice every day.")
                    Text("Tap a practice under the tree of all practice, or a timing under a practice's own tree, to bring those rings forward and see their totals. Tap it again to see every ring.")
                }
            }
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
            .navigationTitle(mode?.title ?? "How it works")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private extension String {
    /// "the feet" → "The feet", for a list.
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
