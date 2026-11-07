import SwiftUI

/// A short walk through the app before the first sit: how a sit is carried, the one tap that
/// matters (tried out for real), the tree, and the offer of a starting plan.
/// Opens on its own the first time, and again from the guide on the tree of all practice.
struct IntroView: View {
    /// Whether a starting plan is already under way, so the last page doesn't offer another.
    let planUnderWay: Bool
    /// Called with true when the meditator chose to start the plan.
    let onFinish: (_ startsPlan: Bool) -> Void
    @State private var page = 0
    /// Started once with the introduction rather than when the practice page appears, since
    /// bringing up the haptic engine blocks for a moment and would stall the swipe onto that page.
    @State private var haptics = SessionHaptics()
    private static let pages = 4

    var body: some View {
        NavigationStack {
            // A plain binding: the paging view animates a swipe itself, and an animated binding
            // makes it run a second animation on top of the first, so the page jumps.
            TabView(selection: $page) {
                welcome.tag(0)
                TryAReturn(haptics: haptics).tag(1)
                rings.tag(2)
                start.tag(3)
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
                    .animation(.easeInOut(duration: 0.2), value: page)
                    .padding(.trailing, 16)
            }
        }
        .onAppear { haptics.start() }
        .onDisappear { haptics.stop() }
    }

    private var welcome: some View {
        IntroPage(symbol: "wind", title: "Welcome to Meditaring") {
            Text("A few quiet minutes, carried by sound and gentle taps, so you can keep your eyes closed the whole way through.")
            Text("You choose a practice and a length, then Begin. A bell rings when the time is up.")
        } footer: {
            next
        }
    }

    private var rings: some View {
        IntroPage(symbol: "tree", title: "A ring for every sit") {
            Text("Each sit grows a ring on a tree, and each return leaves a small mark on it. Every practice has its own tree, and one tree holds them all.")
            Text("A day without a sit takes nothing away. The tree never withers.")
        } footer: {
            next
        }
    }

    private var start: some View {
        IntroPage(symbol: "leaf", title: "A gentle start") {
            Text("Begin with five minutes a day for a week, with a different practice to try each day. Then a little longer each week: seven minutes, then ten, then twelve.")
            Text("The plan moves on with the days you sit, not the calendar, so a day off simply waits for you.")
        } footer: {
            VStack(spacing: 16) {
                if planUnderWay {
                    Text("Your starting plan is under way on the tree of all practice.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    wideButton("Done") { onFinish(false) }
                } else {
                    wideButton("Start the first week") { onFinish(true) }
                    Button("I'll find my own way") { onFinish(false) }
                }
            }
            // A little more room above the page dots than a lone Next button needs.
            .padding(.bottom, 16)
        }
    }

    @ViewBuilder private var skip: some View {
        let button = Button("Skip") { onFinish(false) }
        if #available(iOS 26, *) {
            button.buttonStyle(.glass)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    private var next: some View {
        wideButton("Next") { withAnimation { page += 1 } }
    }

    private func wideButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.title3.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
    }
}

/// One page of the introduction: a symbol, a title, a few lines, and its buttons at the bottom.
private struct IntroPage<Content: View, Footer: View>: View {
    let symbol: String
    let title: String
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            Image(systemName: symbol)
                .font(.system(size: 52, weight: .light))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text(title)
                .font(.title.weight(.light))
                .fontDesign(.serif)
                .multilineTextAlignment(.center)
            VStack(spacing: 14) { content }
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            footer
        }
        .padding(.horizontal, 28)
        // Room for the page dots, which sit at the very bottom of the screen.
        .padding(.bottom, 48)
    }
}

/// The page where a return and a pause are tried on a small sit screen, with the same taps
/// a sit makes, so the first sit holds no surprises.
private struct TryAReturn: View {
    @State private var returns = 0
    @State private var paused = false
    private let haptics: SessionHaptics
    @State private var ripples: [TapRipple] = []

    init(haptics: SessionHaptics) {
        self.haptics = haptics
    }

    var body: some View {
        IntroPage(symbol: "hand.tap", title: "Your mind will wander") {
            Text("That's expected. When you notice, let whatever you find be there for a moment, then tap anywhere on the screen and come back. That tap is a return, and every return is a success: noticing is the skill being trained.")
            Text("Tap with two fingers to pause a sit.")
        } footer: {
            surface
        }
    }

    private var surface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Palette.night)
            Text(message)
                .font(.callout)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .padding(20)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.3), value: message)
            TapRipplesView(ripples: $ripples)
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
        if paused { return "That's a pause. In a sit, Resume carries on where you left off." }
        switch returns {
        case 0: return "Try it: tap here with one finger."
        case 1: return "That's a return. Feel the two taps? A sit gives the same ones, with a soft chime."
        default: return "\(Format.count(returns, "return")). Now try two fingers."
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

#Preview {
    IntroView(planUnderWay: false) { _ in }
}
