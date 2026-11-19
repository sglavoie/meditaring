import SwiftUI

/// The first minutes in the app: a welcome at night that leads straight into a first, one-minute
/// sit, so the first thing anyone does here is sit, not read. Its ring is grown on the summary as
/// any other, and then the pages carry on: the one tap that matters (tried out for real), the tree,
/// and the offer of a starting plan. Opens on its own the first time, and again from the guide,
/// where the welcome leads to the pages instead.
struct IntroView: View {
    /// Whether a starting plan is already under way, so the last page doesn't offer another.
    let planUnderWay: Bool
    /// Begins the first sit, from the welcome. Nil where no sit can begin, as in the guide.
    var beginFirstSit: (() -> Void)? = nil
    /// Set while the first sit covers the introduction. Once it has, the welcome has done its work,
    /// so the introduction comes back on the pages.
    var hidden = false
    /// Whether the tree has a ring yet, so its page can speak of the first one.
    var hasRing = false
    /// Called with true when the meditator chose to start the plan.
    let onFinish: (_ startsPlan: Bool) -> Void
    /// Whether the welcome has led on to the pages.
    @State private var welcomed = false
    @State private var page = 0
    /// Started once with the introduction rather than when the practice page appears, since
    /// bringing up the haptic engine blocks for a moment and would stall the swipe onto that page.
    @State private var haptics = SessionHaptics()
    /// Set once the plan is chosen, when no reminder is on yet: the last page then offers one.
    @State private var offeringReminder = false
    @AppStorage(DailyReminder.enabledKey) private var remindsDaily = false
    private static let pages = 3

    /// The length of the first sit, in minutes.
    static let firstSitMinutes = 1
    /// The practice of the first sit: the natural breath, which asks nothing to be learnt first, so
    /// the eyes can close as soon as it begins. A paced breath would need its prompts read on screen.
    static let firstSitMode = SessionMode.natural

    var body: some View {
        ZStack {
            if welcomed {
                pager.transition(.opacity)
            } else {
                IntroWelcome(begin: beginFirstSit, lookAround: { withAnimation(Motion.change) { welcomed = true } },
                             skip: { onFinish(false) })
                    .transition(.opacity)
            }
        }
        .onAppear { haptics.start() }
        .onDisappear { haptics.stop() }
        // Swapped while still unseen, as it comes back: the welcome stays up as the sit's night falls over it.
        .onChange(of: hidden) { _, hidden in
            guard !hidden else { return }
            var unseen = Transaction()
            unseen.disablesAnimations = true
            withTransaction(unseen) { welcomed = true }
        }
    }

    private var pager: some View {
        NavigationStack {
            // A plain binding: the paging view animates a swipe itself, and an animated binding
            // makes it run a second animation on top of the first, so the page jumps.
            TabView(selection: $page) {
                TryAReturn(haptics: haptics).tag(0)
                rings.tag(1)
                start.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .background(Palette.background.ignoresSafeArea())
            // Laid over the pages rather than put in the toolbar: adding or removing a toolbar
            // item re-lays out the bar under the swipe and snaps the pager onto the last page,
            // while hiding it there leaves the bar's empty glass capsule behind. An overlay can
            // simply fade, without touching the pager's layout.
            .overlay(alignment: .topTrailing) {
                skip
                    .opacity(page < Self.pages - 1 ? 1 : 0)
                    .disabled(page >= Self.pages - 1)
                    .animation(Motion.respond, value: page)
                    .padding(.trailing, 16)
            }
        }
    }

    private var rings: some View {
        IntroPage(symbol: "tree", title: hasRing ? String(localized: "Your first ring", comment: "Summary title and intro page title: the meditator's very first ring")
                                                   : String(localized: "A ring for every sit", comment: "Intro, the page on rings: its title")) {
            if hasRing {
                Text("That sit grew the first ring on your tree. Each sit grows another, and each return leaves a small mark on it. Every practice has its own tree, and one tree holds them all.")
            } else {
                Text("Each sit grows a ring on a tree, and each return leaves a small mark on it. Every practice has its own tree, and one tree holds them all.")
            }
            Text("A day without a sit takes nothing away. The tree never withers.")
        } footer: {
            next
        }
    }

    @ViewBuilder private var start: some View {
        if offeringReminder {
            IntroPage(symbol: "bell", title: ReminderOffer.title) {
                ReminderOffer.lines
            } footer: {
                ReminderOffer { onFinish(true) }
                    .padding(.bottom, 16)
            }
            .transition(.opacity)
        } else {
            planOffer.transition(.opacity)
        }
    }

    private var planOffer: some View {
        IntroPage(symbol: "leaf", title: String(localized: "A gentle start", comment: "Intro, a page's title: the starting plan")) {
            Text("Begin with five minutes a day for a week, with a different practice to try each day. Then a little longer each week: seven minutes, then ten, then twelve.")
            Text("The plan moves on with the days you sit, not the calendar, so a day off simply waits for you.")
        } footer: {
            VStack(spacing: 16) {
                if planUnderWay {
                    Text("Your starting plan is under way on the tree of all practice.")
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    wideButton("Done") { onFinish(false) }
                } else {
                    wideButton("Start the first week") {
                        // A plan is kept by sitting most days, so a reminder is offered with it, once.
                        if remindsDaily { onFinish(true) } else { withAnimation(Motion.change) { offeringReminder = true } }
                    }
                    Button("I'll find my own way") { onFinish(false) }
                }
            }
            // A little more room above the page dots than a lone Next button needs.
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder private var skip: some View {
        Button("Skip") { onFinish(false) }
            .buttonStyle(.woodQuietSmall)
    }

    private var next: some View {
        wideButton("Next") { withAnimation { page += 1 } }
    }

    private func wideButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.wood)
    }
}

/// One page of the introduction: a symbol, a title, a few lines, and its buttons at the bottom.
struct IntroPage<Content: View, Footer: View>: View {
    let symbol: String
    let title: String
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            Image(systemName: symbol)
                .font(.system(size: 52, weight: .light))
                // Set like an illustration, not a control: moss is kept for what can be pressed.
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.serif(.title, weight: .light))
                .multilineTextAlignment(.center)
            VStack(spacing: 14) { content }
                .font(.sans(.body))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            footer
                .controlWidth()
        }
        .readingWidth()
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 28)
        // Room for the page dots, which sit at the very bottom of the screen.
        .padding(.bottom, 48)
    }
}

/// The page where a return and a pause are tried on a small sit screen, with the same taps
/// a sit makes, so the next sit holds no surprises.
private struct TryAReturn: View {
    @State private var returns = 0
    @State private var paused = false
    private let haptics: SessionHaptics
    @State private var ripples: [TapRipple] = []

    init(haptics: SessionHaptics) {
        self.haptics = haptics
    }

    var body: some View {
        IntroPage(symbol: "hand.tap", title: String(localized: "Your mind will wander", comment: "Intro, a page's title: practising a return")) {
            if Hardware.isMac {
                Text("That's expected. When you notice, let whatever you find be there for a moment, then click anywhere on the screen, or press Space, and come back. That click is a return, and every return is a success: noticing is the skill being trained.", comment: "Intro, practising a return, on a Mac")
                Text("Press Esc, or right-click, to pause a sit.", comment: "Intro, practising a return, on a Mac: how to pause")
            } else {
                Text("That's expected. When you notice, let whatever you find be there for a moment, then tap anywhere on the screen and come back. That tap is a return, and every return is a success: noticing is the skill being trained.")
                Text("Tap with two fingers to pause a sit.")
            }
        } footer: {
            surface
        }
    }

    private var surface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Palette.night)
            Text(message)
                .font(.sans(.callout))
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .padding(20)
                .contentTransition(.opacity)
                .animation(Motion.change, value: message)
            TapRipplesView(ripples: $ripples)
            if Hardware.isMac {
                SitKeys(onReturn: tapped, onPause: twoFingerTapped)
            }
            SitTouchSurface(onTap: { point in
                tapped()
                ripples.append(TapRipple(point: point))
            }, onTwoFingerTap: twoFingerTapped)
        }
        .frame(height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement()
        .accessibilityLabel("Practice area. \(message)")
        .accessibilityAddTraits(.allowsDirectInteraction)
        .accessibilityAction(named: "Mark a return", tapped)
        .accessibilityAction(named: "Pause", twoFingerTapped)
    }

    private var message: String {
        if paused { return String(localized: "That's a pause. In a sit, Resume carries on where you left off.", comment: "Intro, the practice area for trying a return: after a two-finger tap; 'Resume' names the paused screen's button") }
        switch returns {
        case 0 where Hardware.isMac: return String(localized: "Try it: click here.", comment: "Intro, the practice area for trying a return, on a Mac: before any click")
        case 0: return String(localized: "Try it: tap here with one finger.", comment: "Intro, the practice area for trying a return: before any tap")
        case 1 where !Hardware.hasHaptics: return String(localized: "That's a return. A sit marks it with a soft chime.", comment: "Intro, the practice area for trying a return, on an iPad or a Mac, which have no haptics: after the first tap")
        case 1: return String(localized: "That's a return. Feel the two taps? A sit gives the same ones, with a soft chime.", comment: "Intro, the practice area for trying a return: after the first tap")
        case _ where Hardware.isMac: return String(localized: "\(Format.count(returns, .return)). Now press Esc.", comment: "Intro, the practice area for trying a return, on a Mac: after more than one click; how many returns, '2 returns'")
        default: return String(localized: "\(Format.count(returns, .return)). Now try two fingers.", comment: "Intro, the practice area for trying a return: after more than one tap; how many returns, '2 returns'")
        }
    }

    private func tapped() {
        paused = false
        returns += 1
        haptics.returned()
    }

    private func twoFingerTapped() {
        paused = true
        haptics.paused()
    }
}

/// The first screen anyone sees here: night, as the launch leaves it, breathing slowly with the
/// breath light, and an invitation to sit for a minute before anything else. Sliding to begin opens
/// a real sit, so its ring is the tree's first. In the guide, where no sit can begin, it leads on.
private struct IntroWelcome: View {
    let begin: (() -> Void)?
    let lookAround: () -> Void
    let skip: () -> Void
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// How to come back, by touch or, on a Mac, by click and keyboard.
    private var wanderLine: Text {
        Hardware.isMac
            ? Text("If your mind wanders, click anywhere or press Space and come back.", comment: "Intro, the welcome, on a Mac")
            : Text("If your mind wanders, tap anywhere and come back.")
    }

    var body: some View {
        ZStack {
            Palette.night.ignoresSafeArea()
            // The breath light, a little softer than in a sit, so the page itself seems to breathe.
            BreathGlowPreview()
                .opacity(0.6)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                VStack(spacing: 14) {
                    Text("Welcome")
                        .font(.serif(.largeTitle, weight: .light))
                        .foregroundStyle(.white.opacity(0.92))
                    Text(begin == nil ? "A few quiet minutes, with your eyes closed." : "Let\u{2019}s begin with a minute together.")
                        .font(.serif(.title3, weight: .light))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .multilineTextAlignment(.center)
                .opacity(shown ? 1 : 0)
                Spacer(minLength: 0)
                VStack(spacing: 12) {
                    if begin == nil {
                        if Hardware.hasHaptics {
                            Text("Sound and gentle taps carry the breath, so you can close your eyes.")
                        } else {
                            Text("Sound carries the breath, so you can close your eyes.", comment: "Intro, the welcome as the guide shows it, on an iPad or a Mac, which have no haptics")
                        }
                        wanderLine
                        Text("A bell rings when the time is up.")
                    } else {
                        // Everything the first minute holds, said here: once the eyes close, nothing new comes.
                        Text("Close your eyes and breathe as you normally do. There\u{2019}s nothing to follow.")
                        wanderLine
                        Text("A bell rings when the minute is up. Open your eyes when you\u{2019}re ready.")
                    }
                }
                .font(.sans(.callout))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.6))
                .opacity(shown ? 1 : 0)
                .padding(.bottom, 36)
                VStack(spacing: 18) {
                    if let begin {
                        SlideToBegin(action: begin)
                        Button("Look around first", action: lookAround)
                            .foregroundStyle(.white.opacity(0.7))
                    } else {
                        Button(action: lookAround) {
                            Text("Next")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.wood)
                        Button("Skip", action: skip)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .controlWidth()
                .opacity(shown ? 1 : 0)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        // After dark, whatever the system's appearance: the slide's after-dark colours stand out on the night.
        .environment(\.colorScheme, .dark)
        // The launch ripple plays over this on a cold start; the words come up once it has cleared.
        .task {
            guard !reduceMotion else { return shown = true }
            try? await Task.sleep(for: .seconds(LaunchRipple.duration - 0.4))
            withAnimation(.easeInOut(duration: 1.6)) { shown = true }
        }
    }
}

#Preview {
    IntroView(planUnderWay: false) { _ in }
}
