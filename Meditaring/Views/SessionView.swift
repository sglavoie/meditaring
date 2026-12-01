import SwiftUI

/// The sit, laid over the home screen rather than presented, so it can open and close as light
/// does: night falls slowly over the tree as a sit begins, and at the bell it brightens into the
/// summary like dawn. The summary then carries its tree back to the one waiting beneath.
struct SessionLayer: View {
    let session: SessionController
    /// The tree of the page the sit began from, which the summary grows its new ring on.
    let tree: TreeData
    let shape: TrunkShape
    /// Where that tree is on the home screen.
    let homeFrame: () -> CGRect?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if session.isPresented {
                SessionView(session: session, tree: tree, shape: shape, homeFrame: homeFrame)
                    .transition(.opacity)
            }
        }
        .animation(session.isPresented ? (reduceMotion ? SessionView.nightfall : SessionView.nightfallAfterSunset) : .easeOut(duration: 0.4), value: session.isPresented)
    }
}

/// Deliberately almost nothing: a black screen (OLED pixels off) that's one big catch button.
/// It's built to be used with eyes closed; sound and haptics carry the breath. A two-finger tap
/// pauses, and ending or discarding a sit early is done from the paused screen.
struct SessionView: View {
    let session: SessionController
    let tree: TreeData
    let shape: TrunkShape
    let homeFrame: () -> CGRect?
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    @AppStorage(BreathLight.key) private var breathLight = BreathLight.defaultOn
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The text starts bright so it can be read while settling in, then fades to its resting level.
    @State private var dimmed = false
    /// The stage shown before the latest change, so each change can take its own time.
    @State private var shownStep = Step.idle
    @State private var ripples: [TapRipple] = []
    /// Whether the summary is handing its tree back to the home screen, so the paper behind it clears.
    @State private var goingHome = false
    /// Whether the opening ripple has played, once a sit.
    @State private var opened = false

    /// How slowly the night falls as a sit begins.
    static let nightfall = Animation.easeInOut(duration: 1.2)
    /// How the light goes down over the tree as a sit begins: the sun setting over the slice.
    static let sunset = Animation.easeInOut(duration: 1.5)
    /// The night closes in once the sun is low, so the setting can be seen before the dark.
    static let nightfallAfterSunset = nightfall.delay(0.55)
    /// How slowly the screen brightens into the summary at the end.
    static let dawn = Animation.easeInOut(duration: 2.4)

    enum Step: Equatable {
        case idle, checkingIn, running, paused, resting, finished

        init(_ stage: SessionController.Stage) {
            self = switch stage {
            case .idle: .idle
            case .checkingIn: .checkingIn
            case .running: .running
            case .paused: .paused
            case .resting: .resting
            case .finished: .finished
            }
        }
    }

    private var step: Step { Step(session.stage) }

    /// Into the sit, slowly; between the sit and its pause, briskly, since the eyes are open
    /// anyway; and out of it into the summary, slowest of all.
    private var change: Animation {
        switch (shownStep, step) {
        case (_, .finished): Self.dawn
        case (.running, .paused), (.paused, .running): .easeInOut(duration: 0.4)
        case (_, .running): Self.nightfall
        default: .easeInOut(duration: 0.5)
        }
    }

    var body: some View {
        ZStack {
            // An opaque sky behind every stage, night turning to paper at the end, so the home
            // screen never shows through while one stage crossfades into the next.
            sky
                .ignoresSafeArea()
                .opacity(goingHome ? 0 : 1)
                .animation(.easeInOut(duration: 0.45).delay(0.4), value: goingHome)
            switch session.stage {
            case .finished(let summary):
                SummaryView(summary: summary, tree: summary.saved ? tree : nil, shape: shape, homeFrame: homeFrame,
                            onRate: session.rateMood, onCarve: session.carve, onUndo: session.undo,
                            onDone: session.dismissSummary,
                            onLeaving: { goingHome = true })
                    .shakeToUndoSit(session: session) { true }
                    .transition(.opacity)
            case .checkingIn:
                CheckInView(session: session)
                    .transition(.opacity)
            case .paused(let cause):
                PausedView(session: session, cause: cause)
                    .transition(.opacity)
            case .resting:
                RestingAfterBell(onOpen: session.eyesOpened)
                    .transition(.opacity)
            case .idle, .running:
                running
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.3) : change, value: step)
        .onChange(of: step) { shownStep = step }
        .onAppear { shownStep = step }
        .accessibilityAddTraits(.isModal)
    }

    /// Night during the sit; at the end, paper, or paper under a lamp when the sit ended after dark.
    private var sky: Color {
        guard case .finished(let summary) = session.stage else { return Palette.night }
        return summary.night ? Palette.lamplight : Palette.background
    }

    private var running: some View {
        ZStack {
            Palette.night.ignoresSafeArea()
            SitScreenText(
                prompt: prompt,
                showHint: showHint,
                promptOpacity: promptOpacity,
                hintOpacity: dimmed && dims ? SitTextBrightness.hint(forPrompt: level) : SitTextBrightness.brightHint
            )
            .animation(Motion.speak, value: session.moment.phase)
            .animation(Motion.speak, value: session.moment.focus)
            .animation(Motion.speak, value: session.moment.count)
            // Over the text's own night, which is opaque; the glow is soft enough to read through.
            if breathLight && session.mode.pattern() != nil {
                BreathGlow(level: session.isFaceDown ? 0
                           : BreathLight.level(session.moment, topsUp: session.mode == .cyclicSigh)
                               * session.plan.breathCue(at: session.elapsed))
                    // The breath moves on ten times a second; this smooths the steps between.
                    .animation(.linear(duration: 0.12), value: session.moment.progress)
                    .animation(.easeInOut(duration: 0.6), value: session.isFaceDown)
            }
            if let why = shownWhy {
                WhyOnSitScreen(text: why)
                    .transition(.opacity)
            }
            // A drop into still water as the sit opens; a resumed sit carries on without one.
            if !opened && !reduceMotion {
                OpeningRipple { opened = true }
            }
            TapRipplesView(ripples: $ripples)
            SitKeys(onReturn: session.screenTapped, onUndo: { session.undoCatch() }, onPause: session.screenPaused,
                    onDiscard: session.askToDiscard)
            SitTouchSurface(onTap: tapped, onDoubleTap: doubleTapped, onTwoFingerTap: session.screenPaused)
                .ignoresSafeArea()
        }
        .animation(.easeInOut(duration: 2), value: shownWhy == nil)
        .task {
            try? await Task.sleep(for: .seconds(SitTextBrightness.brightSeconds))
            withAnimation(.easeInOut(duration: 2)) { dimmed = true }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityElement()
        .accessibilityLabel(shownWhy.map { String(localized: "Meditation in progress. You wrote: \($0). \(prompt)", comment: "VoiceOver, the sit screen: while the meditator's own reason for sitting shows, then what the screen says now ('feel the feet', or the breath's step)") }
                            ?? String(localized: "Meditation in progress. \(prompt)", comment: "VoiceOver, the sit screen: then what the screen says now ('feel the feet', or the breath's step)"))
        .accessibilityHint(Hardware.isMac
            ? Text("Click or press Space when you notice your mind has wandered. Double-click or press Command-Z to undo the last return. Press Escape to pause, or Command-Delete to discard the sit.", comment: "VoiceOver, the sit screen on a Mac: how to mark a return, take the last one back, pause, and discard the sit")
            : Text("Tap when you notice your mind has wandered. Double-tap to undo the last return. Tap with two fingers to pause.", comment: "VoiceOver, the sit screen: how to mark a return, take the last one back, and pause"))
        .accessibilityAddTraits(.allowsDirectInteraction)
        .accessibilityAction(named: Text("Undo last return", comment: "VoiceOver, the sit screen: an action that takes back the last return marked")) {
            session.undoCatch()
        }
        .accessibilityAction(named: Text("Discard sit", comment: "VoiceOver, the sit screen: an action that pauses the sit and asks whether to discard it")) {
            session.askToDiscard()
        }
        .accessibilityAction(.magicTap) { session.pause() }
        .accessibilityAction(.escape) { session.pause() }
    }

    /// A return answers where the finger landed with a faint gold ripple, for a sit with eyes
    /// open. A tap that didn't count, face down or too soon after the last, leaves none.
    private func tapped(at point: CGPoint) {
        let before = session.catchCount
        session.screenTapped()
        if session.catchCount > before { ripples.append(TapRipple(point: point)) }
    }

    /// A return taken back leaves only a faint dot where the finger landed, fading where it is.
    /// With Reduce Motion, or when there was nothing to take back, there's none.
    private func doubleTapped(at point: CGPoint) {
        if session.screenDoubleTapped() && !reduceMotion { ripples.append(TapRipple(point: point, kind: .undo)) }
    }

    /// Names where attention rests now, in the practice's own words, or which of the meditator's
    /// own parts it is, or which way a sweeping scan is going.
    private var focusPrompt: String {
        session.mode.focusPrompt(session.moment, in: session.plan)
    }

    /// The meditator's own words, through the first seconds of the sit, if this sit offers them.
    private var shownWhy: String? {
        session.elapsed < Why.showsForSeconds ? session.why : nil
    }

    private var promptOpacity: Double {
        dimmed && dims ? level : SitTextBrightness.brightPrompt
    }

    private var prompt: String {
        switch session.moment.phase {
        case .settling: String(localized: "settle in, eyes closed if you like", comment: "The sit screen: the words under the breath ring, as the sit begins. An invitation, not an instruction: some practices, like a body scan, may be followed with eyes open at first")
        case .open: session.moment.count > 0
            ? String(localized: "count \(session.moment.count)", comment: "The sit screen: the words under the breath ring, in Natural breath counting its breaths: the breath being counted, 1 to 10")
            : String(localized: "breathe naturally", comment: "The sit screen: the words under the breath ring, with no paced breath")
        case .inhale: String(localized: "in through the nose", comment: "The sit screen: the words under the breath ring, while breathing in (also in Fine-tuning's preview)")
        case .topUp: String(localized: "a little more", comment: "The sit screen: the words under the breath ring, the cyclic sigh's second, shorter sip in")
        case .holdIn: String(localized: "hold", comment: "The sit screen: the words under the breath ring, holding with full lungs")
        case .holdOut: String(localized: "rest, empty", comment: "The sit screen: the words under the breath ring, resting with empty lungs")
        case .exhale: String(localized: "slowly out", comment: "The sit screen: the words under the breath ring, while breathing out")
        case .focus: focusPrompt
        // The wish itself, as the voice says it: the meditator's to offer silently.
        case .closing: MettaClose.wish
        case .overtime: session.mode.isBreathPractice
            ? String(localized: "time is up, breathe naturally", comment: "The sit screen: the words under the breath ring, after the bell, sitting on, in a breath practice")
            : String(localized: "time is up, rest as you are", comment: "The sit screen: the words under the breath ring, after the bell, sitting on, in the other practices")
        case .finished: ""
        }
    }
}

/// The meditator's own reason to sit, in their words, above the breath prompt while the sit settles in.
private struct WhyOnSitScreen: View {
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Text("\u{201C}\(text)\u{201D}", comment: "The meditator's own words, in the language's quotation marks: a carved word or a reason to sit")
                .font(.serif(.title3, weight: .light))
                .italic()
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(SitTextBrightness.brightPrompt))
            Text("your words")
                .font(.sans(.footnote))
                .foregroundStyle(.white.opacity(SitTextBrightness.brightHint))
        }
        .padding(.horizontal, 36)
        .frame(maxHeight: .infinity, alignment: .top)
        // A third of the way down, clear of the breath prompt at the centre.
        .padding(.top, 140)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// After the bell, the sit stays dark: eyes may still be closed, and the summary's dawn would wake
/// them. Picking up the phone or a tap brings it up. A line fades in for an open eye, so the
/// stillness reads as a choice and not a stall.
private struct RestingAfterBell: View {
    let onOpen: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    @State private var shown = false

    var body: some View {
        ZStack {
            Palette.night.ignoresSafeArea()
            VStack {
                Spacer()
                Text("rest here as long as you like")
                    // The app speaking, so in the serif, as on every page it speaks from.
                    .font(.serif(.title2, weight: .light))
                    .foregroundStyle(.white.opacity(shown ? level : 0))
                Spacer()
                openHint
                    .font(.sans(.footnote))
                    .foregroundStyle(.white.opacity(shown ? SitTextBrightness.hint(forPrompt: level) : 0))
                    .padding(.bottom, 24)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            SitKeys(onReturn: onOpen, onPause: onOpen)
            SitTouchSurface(onTap: { _ in onOpen() }, onTwoFingerTap: onOpen)
                .ignoresSafeArea()
        }
        // Once the bell has had a few seconds to itself.
        .task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.easeInOut(duration: 3)) { shown = true }
        }
        // Back from a locked screen, the eyes are open: the phone was just unlocked to look.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { onOpen() }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityElement()
        .accessibilityLabel("The sit is over. Rest here as long as you like.")
        .accessibilityHint("Double-tap to see your ring.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
        .accessibilityAction(.magicTap, onOpen)
    }

    /// An iPhone can be picked up to bring the summary; an iPad is more often on a stand, and a Mac
    /// can't tell.
    private var openHint: Text {
        if Hardware.isMac {
            Text("Click or press Space to see your ring", comment: "After the bell, at the foot of the dark screen on a Mac")
        } else if Hardware.isPad {
            Text("Tap to see your ring", comment: "After the bell, at the foot of the dark screen on an iPad")
        } else {
            Text("Pick up the phone or tap to see your ring")
        }
    }
}
