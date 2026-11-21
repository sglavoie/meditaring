import SwiftUI

/// After a sit: the tree it was sat for grows its new ring, clockwise from twelve o'clock, each
/// return ticking in as the ring reaches it, felt as a light tap and heard as a note a step higher
/// than the last. The ring is laid down close up, the slice turning beneath it like a lathe, then
/// the view pulls back to the whole tree. Done carries the tree back down to its place on the home
/// screen. After dark it all comes up in lamplight rather than daylight.
struct SummaryView: View {
    let summary: SitSummary
    /// The tree with this sit's ring outermost; nil when the sit was too short to keep.
    var tree: TreeData? = nil
    var shape: TrunkShape = .all
    /// Where the same tree is on the home screen, for Done to carry this one back to.
    var homeFrame: () -> CGRect? = { nil }
    let onRate: (Mood) -> Void
    var onCarve: (String) -> Void = { _ in }
    let onUndo: () -> Void
    let onDone: () -> Void
    /// Called as the tree sets off home, so whatever lies behind the summary can clear too.
    var onLeaving: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    /// How far round the new ring has grown.
    @State private var growth = 0.0
    @State private var treeFrame = CGRect.zero
    /// Where the tree is heading, once Done is tapped.
    @State private var leaving: CGRect?
    @State private var settled = false
    /// Whether what follows the ring has come in: a milestone, Carve a word and the notes below. It
    /// waits for a moment of stillness after the ring has closed, so the ring lands. How you feel
    /// doesn't wait: see `asideShown`.
    @State private var revealed = false
    /// Whether Done has come in. When the summary asks how you feel, it follows the question by a
    /// moment, so eyes just opened read the question before they find the way out.
    @State private var doneShown = false
    /// How long Done waits behind the question.
    static let doneDelaySeconds = 2.0
    /// How long nothing moves once the ring has closed, with the low C ringing out over it.
    static let stillSeconds = 2.4
    /// The slice swelling for a breath as the ring closes, as if it had taken the sit in.
    @State private var swell = false
    /// The new ring's gold, fading once it has closed.
    @State private var glow = 1.0
    /// How close in the view is, 1 at the bark while the ring is laid down, 0 for the whole tree.
    @State private var closeUp = 1.0
    /// For a first ring: whether the drop has fallen and the pith appeared.
    @State private var sown = false
    @State private var chime = ReturnChime()
    /// The word being carved, while its field is open.
    @State private var carving: String?
    @FocusState private var carvingFocused: Bool

    /// The returns the new ring holds, where each fell round it.
    private var marks: [Double] { tree?.rings.last?.marks ?? [] }

    /// Slow enough for the slice to turn without hurry and for each return's note to ring.
    private var growSeconds: Double { ReturnChime.tuneSeconds(returns: marks.count) }

    /// The tree's very first ring, which grows from a drop rather than from close up.
    private var isFirstRing: Bool {
        guard let tree else { return false }
        return tree.rings.count == 1 && tree.rings[0].kind == .growth
    }

    /// When the new ring's sit began.
    private var sitDate: Date { tree?.rings.last?.start ?? .now }

    /// How far in the close-up looks.
    private static let closeUpScale = 2.3
    /// The most room the slice takes: the summary is where a sit lands, so the tree is big here.
    private static let treeSide = 320.0
    /// The lens while close, against the slice's own size: wider, so the ring being laid down fills
    /// most of the screen’s width, but short of the title below it even at the top of the swell.
    private static let lensScale = 1.04
    /// How far the slice swells as it takes the ring in: enough to be seen, once.
    private static let swellScale = 1.07

    /// The top of the new ring, where it starts growing and where, as the slice turns, its growing
    /// tip always is: as an offset from the tree's centre.
    private var tip: CGSize {
        guard let tree, treeFrame.width > 0,
              let point = TreeRingView.point(onRing: tree.rings.count - 1, fraction: 0, in: treeFrame.size,
                                             rings: tree.rings, shape: shape)
        else { return .zero }
        return CGSize(width: point.x - treeFrame.width / 2, height: point.y - treeFrame.height / 2)
    }

    /// Whether the ring is laid down close up: on every tree but a first, which is small anyway.
    private var closesIn: Bool { !reduceMotion && !isFirstRing && tree != nil }

    /// Close in, the tip sits near the top of the lens, a sliver of bark above it and the
    /// wood the ring grows round below. Pulling back, the tree returns to where it's laid out.
    private var closeUpOffset: CGSize {
        let target = CGSize(width: 0, height: -treeFrame.height * 0.36)
        return CGSize(width: closeUp * (target.width - tip.width * Self.closeUpScale),
                      height: closeUp * (target.height - tip.height * Self.closeUpScale))
    }

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 12)
            if let tree, !tree.rings.isEmpty {
                TreeRingView(rings: tree.rings, growth: growth, newRingGlow: glow, shape: shape,
                             lifelike: true, castsShadow: false, oneWood: tree.oneWood)
                    // The light comes up once the ring has closed, rising over the slice from the near
                    // rim as the sun does, or the lamp turned up after dark: until then part of the
                    // slice is still to grow. The rise takes its time; the light is there at once.
                    .overlay {
                        WoodSheen(rings: tree.rings, shape: shape, sunset: settled || reduceMotion ? 0 : 1, rising: true)
                            .animation(.easeInOut(duration: 2.2), value: settled)
                            .opacity(settled || reduceMotion ? 1 : 0)
                            .animation(.easeOut(duration: 0.6), value: settled)
                    }
                    .animation(.easeInOut(duration: 1.2), value: settled)
                    // The slice turns beneath the growing ring, so its tip stays at twelve o'clock
                    // under the close-up; one full turn brings it back as it was.
                    .rotationEffect(.degrees(closesIn ? -360 * growth : 0))
                    .scaleEffect(1 + (Self.closeUpScale - 1) * closeUp)
                    .offset(closeUpOffset)
                    // Seen through a round lens while close, a little wider than the slice will
                    // be, so the ring is laid down nearly edge to edge; it opens out to the whole slice.
                    .mask { Circle().scale(Self.lensScale + (1.8 - Self.lensScale) * (1 - closeUp)) }
                    .scaleEffect(swell ? Self.swellScale : 1)
                    .shadow(color: Wood.bark.opacity(0.28), radius: 14, x: 0, y: 9)
                    .opacity(isFirstRing && !sown && !reduceMotion ? 0 : 1)
                    .scaleEffect(isFirstRing && !sown && !reduceMotion ? 0.8 : 1)
                    .overlay { if isFirstRing && !reduceMotion { FirstDrop(sown: sown) } }
                    .background { LampPool() }
                    .frame(maxWidth: Self.treeSide, maxHeight: Self.treeSide)
                    .frame(minHeight: 96)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                        // Measured inside the move home, so once it sets off its frame moves with
                        // it; following that would chase its own tail.
                        if leaving == nil { treeFrame = frame }
                    }
                    .modifier(CarriedHome(from: treeFrame, to: leaving))
                    // A soft settle once the ring has closed.
                    .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.9), trigger: settled)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 20) {
                // On as many lines as they need: on a short screen, as on iPhone Duo's outer display,
                // the tree above gives up its room first, rather than the ring's name being cut off.
                Text(title)
                    .font(.serif(.title, weight: .light))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)
                Text(details)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if isFirstRing {
                    Text("Every tree begins with one.")
                        .font(.serif(.callout))
                        .italic()
                        .foregroundStyle(.secondary)
                }
                ReturnsLine(returns: summary.returns, marks: marks, growth: growth) { chime.play($0) }
                    .font(.sans(.title3))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                if summary.saved {
                    carved
                }
                // Beside the ring, at most one thing more: see `SummaryAside`.
                Group {
                    switch aside {
                    case .ending(let text), .note(let text):
                        Text(text)
                            .font(.sans(.footnote))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    case .milestone(let text):
                        Text(text)
                            .font(.serif(.callout))
                            .italic()
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    case .mood:
                        mood
                    case nil:
                        EmptyView()
                    }
                }
                .opacity(asideShown ? 1 : 0)
                .allowsHitTesting(asideShown)
                .accessibilityHidden(!asideShown)
            }
            .opacity(leaving == nil ? 1 : 0)
            Spacer(minLength: 12)
            HStack(spacing: 12) {
                Button(action: done) {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.wood)
                .opacity(doneVisible ? 1 : 0)
                .allowsHitTesting(doneVisible)
                .accessibilityHidden(!doneVisible)
                if summary.saved {
                    more
                }
            }
            .controlWidth()
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .opacity(leaving == nil ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // After dark the summary reads as a lamplit page: light text on warm, dim paper.
        .environment(\.colorScheme, summary.night ? .dark : colorScheme)
        // The status bar keeps the system's appearance, which would be dark text on the lamplit page.
        .statusBarHidden(summary.night)
        .background {
            // The paper fades a little after the tree sets off, so the home screen comes up
            // around it as it lands.
            (summary.night ? Palette.lamplight : Palette.background)
                .ignoresSafeArea()
                .opacity(leaving == nil ? 1 : 0)
                .animation(.easeInOut(duration: 0.45).delay(0.4), value: leaving == nil)
        }
        #if DEBUG
        // MEDITARING_DEBUG_DONE_AFTER=8 taps Done that many seconds in, to check the way home.
        .task {
            guard let after = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_DONE_AFTER"].flatMap(Double.init)
            else { return }
            try? await Task.sleep(for: .seconds(after))
            done()
        }
        #endif
        .task {
            guard asksMoodNow else { return }
            try? await Task.sleep(for: .seconds(Self.doneDelaySeconds))
            withAnimation(.easeInOut(duration: 0.8)) { doneShown = true }
        }
        // Keyed on the tree's rings: the summary can come up a moment before the home screen's
        // tree has taken in the sit just saved, a first ring's tree still bare. The ring grows once
        // it's there, starting over if it arrives while the old tree was already growing.
        .task(id: tree?.rings.count) {
            try? await grow()
        }
    }

    /// The ring grows, closes, and the view pulls back; then what follows comes in. Cancelled,
    /// it stops where it is rather than rushing to the end.
    private func grow() async throws {
        guard !reduceMotion, let tree else {
            growth = 1
            glow = 0
            closeUp = 0
            sown = true
            revealed = true
            return
        }
        // Waiting for the sit's ring to reach the tree.
        guard !tree.rings.isEmpty else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            growth = 0
            glow = 1
            closeUp = 1
            sown = false
            settled = false
            revealed = false
        }
        // The tune, and the low C it comes home to; a first ring's drop sounds that C too.
        let sounds = !summary.silent && (summary.returns > 0 || isFirstRing)
        if sounds { chime.prepare() }
        if !closesIn { closeUp = 0 }
        if isFirstRing {
            // A drop falls where the pith will be, and the slice's first wood appears around it.
            try await Task.sleep(for: .seconds(1.2))
            withAnimation(.easeOut(duration: 1.4)) { sown = true }
            if sounds { chime.resolve() }
            try await Task.sleep(for: .seconds(1.2))
        } else {
            // Once the dawn has mostly come up, with the bell still ringing out.
            try await Task.sleep(for: .seconds(1.6))
        }
        withAnimation(.easeInOut(duration: growSeconds)) { growth = 1 }
        try await Task.sleep(for: .seconds(growSeconds))
        settled = true
        // The slice takes the ring in: one slow breath out and back, under the low C.
        withAnimation(.easeOut(duration: 0.9)) { swell = true }
        Task {
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeInOut(duration: 1.5)) { swell = false }
        }
        // The returns' tune comes home as the ring closes.
        if sounds && summary.returns > 0 { chime.resolve() }
        // A moment of stillness with the ring wide and closed and the low C ringing out over it,
        // then the view pulls back and it settles in among the others.
        try await Task.sleep(for: .seconds(Self.stillSeconds))
        withAnimation(.easeInOut(duration: 1.8)) { closeUp = 0 }
        withAnimation(.easeOut(duration: 2.6)) { glow = 0 }
        // Only then does anything else come in, once the tree is whole again.
        try await Task.sleep(for: .seconds(1.6))
        withAnimation(.easeInOut(duration: 1.2)) { revealed = true }
    }

    /// Named for when it grew: "A November evening ring". A first ring is named as one.
    private var title: String {
        guard summary.saved else { return String(localized: "Sit ended", comment: "Summary title, after a sit too short to grow a ring") }
        if isFirstRing {
            return shape == .all ? String(localized: "Your first ring", comment: "Summary title and intro page title: the meditator's very first ring")
                : String(localized: "Your first \(summary.mode.titleInSentence) ring", comment: "Summary title: the first ring of a practice's own tree; the practice as named mid-sentence, e.g. 'Your first body scan ring'")
        }
        return DayLight.ringName(sitDate)
    }

    /// The word or line carved into the ring, or the field carving it. Offered from the menu beside
    /// Done rather than asked for here, so the quiet under the ring stays quiet.
    @ViewBuilder
    private var carved: some View {
        if let carving {
            TextField("A word for this ring", text: Binding { carving } set: {
                self.carving = String($0.prefix(SessionController.carvedLimit))
            })
            .font(.serif(.body).italic())
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($carvingFocused)
            .padding(.horizontal, 48)
            .onSubmit(finishCarving)
            .onChange(of: carvingFocused) { _, focused in if !focused { finishCarving() } }
            .onAppear { carvingFocused = true }
        } else if !summary.note.isEmpty {
            Button {
                carving = summary.note
            } label: {
                Text("\u{201C}\(summary.note)\u{201D}", comment: "The meditator's own words, in the language's quotation marks: a carved word or a reason to sit")
                    .font(.serif(.body).italic())
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Changes the word carved into this ring.")
        }
    }

    /// What a kept sit can still do, beside Done: carve a word into its ring, or be undone when it
    /// was short enough to have begun by mistake.
    private var more: some View {
        Menu {
            Button(summary.note.isEmpty ? "Carve a word" : "Change the word", systemImage: "pencil.line") {
                carving = summary.note
            }
            if summary.canUndo {
                Button("Undo sit", systemImage: "arrow.uturn.backward", role: .destructive, action: onUndo)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.sans(.body, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 50, height: 50)
                .background(Circle().fill(Color(.secondarySystemFill)))
                .contentShape(Circle())
        }
        .accessibilityLabel("More")
        .accessibilityHint(summary.canUndo ? "Carve a word into this ring, or undo the sit."
                                           : "Carve a word into this ring, kept with it on the tree.")
        .opacity(revealed ? 1 : 0)
        .allowsHitTesting(revealed)
    }

    private func finishCarving() {
        guard let carving else { return }
        onCarve(carving)
        self.carving = nil
    }

    /// The one thing shown beside the ring, if any.
    private var aside: SummaryAside? { summary.aside(milestone: milestone) }

    /// Whether the one thing beside the ring is the question of how you feel. It's there from the
    /// start, while the ring grows: had it waited for the ring to land, Done would have come first,
    /// and eyes just opened would tap it and miss the question.
    private var asksMoodNow: Bool { aside == .mood }

    /// Whether the thing beside the ring is showing: the question at once, anything else once revealed.
    private var asideShown: Bool { revealed || asksMoodNow }

    /// Whether Done can be seen and tapped: at once, unless it waits behind the question.
    private var doneVisible: Bool { doneShown || !asksMoodNow }

    /// The milestones this sit reached, each of which left a knot in the wood.
    private var milestone: String? {
        guard let knots = tree?.rings.last?.knots, !knots.isEmpty else { return nil }
        return knots.map(\.title).joined(separator: ". ") + ". "
            + String(localized: "A knot has formed in the wood.", comment: "Summary, beside the ring: follows the milestones reached, each a sentence, 'Your 10th sit.'")
    }

    /// The tree flies back to its place on the home screen and the summary fades from around it.
    private func done() {
        guard leaving == nil else { return }
        guard tree != nil, !reduceMotion, let target = homeFrame(), treeFrame.width > 0 else {
            onDone()
            return
        }
        onLeaving()
        withAnimation(.easeInOut(duration: 0.8)) {
            leaving = target
            closeUp = 0
        }
        Task {
            try? await Task.sleep(for: .seconds(0.85))
            onDone()
        }
    }

    /// How the meditator feels now, beside how they felt before when they said.
    private var mood: some View {
        VStack(spacing: 8) {
            Text("How do you feel now?")
                .font(.sans(.headline))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            MoodScale(selection: summary.moodAfter, onSelect: onRate)
            if let before = summary.moodBefore {
                Text("Before: \(before.titleInSentence)", comment: "Summary, under the mood scale: how the meditator felt before the sit, as named mid-sentence")
                    .font(.sans(.footnote))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
    }

    private var details: String {
        var parts = [summary.mode.title, duration]
        if summary.extraMinutes * 60 >= 1 {
            parts.append(String(localized: "\(Format.sitLength(seconds: summary.extraMinutes * 60)) extra", comment: "Summary, the sit's details: time sat on after the bell, '2 min extra'"))
        }
        if let breaths = summary.breaths {
            parts.append(Format.count(breaths, .breath))
        }
        return parts.joined(separator: " · ")
    }

    private var duration: String {
        Format.sitLength(seconds: summary.minutes * 60)
    }

}

/// "You came back 7 times", counting up as the growing ring reaches each return.
private struct ReturnsLine: View, @MainActor Animatable {
    let returns: Int
    let marks: [Double]
    var growth: Double
    /// Called with each return the ring reaches, counting from 1, as it's reached.
    var onReach: (Int) -> Void = { _ in }

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    /// The returns the ring has reached so far: all of them once it's grown, or with no ring to grow.
    private var shown: Int {
        guard growth < 1, marks.count == returns else { return returns }
        return marks.filter { $0 <= growth }.count
    }

    var body: some View {
        Group {
            switch returns {
            case 0: Text("A quiet sit, with no returns marked.", comment: "Summary, beside the ring: a sit with no returns")
            case 1: Text("You came back once. That moment of noticing is the practice.", comment: "Summary, beside the ring: a sit with one return")
            default:
                Text("You came back \(Text(Format.number(shown)).monospacedDigit()) times. Each one is the practice.", comment: "Summary, beside the ring: a sit's returns, more than one; the number counts up as the ring grows")
            }
        }
        .contentTransition(.numericText(value: Double(shown)))
        // Always on as many lines as it needs: with the rating below it, a short screen would
        // otherwise cut it to one line ("Each one is t…").
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: shown) { old, new in
            guard growth < 1, new > old else { return }
            onReach(new)
        }
        .accessibilityLabel(Self.final(returns))
    }

    private static func final(_ returns: Int) -> String {
        switch returns {
        case 0: String(localized: "A quiet sit, with no returns marked.", comment: "Summary, beside the ring: a sit with no returns")
        case 1: String(localized: "You came back once. That moment of noticing is the practice.", comment: "Summary, beside the ring: a sit with one return")
        default: String(localized: "You came back \(Format.number(returns)) times. Each one is the practice.", comment: "Summary, beside the ring: a sit's returns, more than one; the number counts up as the ring grows")
        }
    }
}

/// A tree's very first ring begins as the app does: a drop falls into still water where the pith
/// will be, and a gold ripple spreads out from it as the wood appears.
private struct FirstDrop: View {
    let sown: Bool

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle()
                    .strokeBorder(Wood.glow, lineWidth: 2)
                    .frame(width: side * (sown ? 1.3 : 0.04), height: side * (sown ? 1.3 : 0.04))
                    .opacity(sown ? 0 : 0.9)
                Circle()
                    .fill(Wood.glow)
                    .frame(width: 8, height: 8)
                    .offset(y: sown ? 0 : -side * 0.35)
                    .opacity(sown ? 0 : 1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeOut(duration: 1.6), value: sown)
        }
        .allowsHitTesting(false)
    }
}

/// Moves and scales a view from where it's laid out to another frame on screen.
private struct CarriedHome: ViewModifier {
    let from: CGRect
    let to: CGRect?

    func body(content: Content) -> some View {
        let scale = to.map { from.width > 0 ? $0.width / from.width : 1 } ?? 1
        content
            .scaleEffect(scale)
            .offset(x: to.map { $0.midX - from.midX } ?? 0, y: to.map { $0.midY - from.midY } ?? 0)
    }
}

#Preview {
    SummaryView(summary: SitSummary(mode: .cyclicSigh, minutes: 9, extraMinutes: 4, breaths: 30, returns: 7, completed: true,
                                    pauses: [SitPause(offset: 90, seconds: 140, cause: .interruption)],
                                    asksMood: true, moodBefore: .slightlyUnpleasant),
                onRate: { _ in }, onUndo: {}, onDone: {})
}
