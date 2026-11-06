import SwiftUI

/// After a sit: the tree it was sat for grows its new ring, clockwise from twelve o'clock, each
/// return ticking in as the ring reaches it and felt as a light tap. Done carries the tree back
/// down to its place on the home screen.
struct SummaryView: View {
    let summary: SitSummary
    /// The tree with this sit's ring outermost; nil when the sit was too short to keep.
    var tree: TreeData? = nil
    var shape: TrunkShape = .all
    /// Where the same tree is on the home screen, for Done to carry this one back to.
    var homeFrame: () -> CGRect? = { nil }
    let onRate: (Mood) -> Void
    let onUndo: () -> Void
    let onDone: () -> Void
    /// Called as the tree sets off home, so whatever lies behind the summary can clear too.
    var onLeaving: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// How far round the new ring has grown.
    @State private var growth = 0.0
    @State private var treeFrame = CGRect.zero
    /// Where the tree is heading, once Done is tapped.
    @State private var leaving: CGRect?
    @State private var settled = false
    /// The new ring's gold, fading once it has closed.
    @State private var glow = 1.0
    /// How much wider than it is the new ring is drawn, so it can be seen growing on a tree of
    /// years. Once it has closed it settles to its true width among the others.
    @State private var emphasis = 1.0

    /// The returns the new ring holds, where each fell round it.
    private var marks: [Double] { tree?.rings.last?.marks ?? [] }

    private var growSeconds: Double { min(3, 1.4 + 0.12 * Double(marks.count)) }

    var body: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 12)
            if let tree, !tree.rings.isEmpty {
                TreeRingView(rings: tree.rings, growth: growth, newRingGlow: glow, shape: shape,
                             emphasis: reduceMotion ? 0 : emphasis, lifelike: true)
                    // The light comes up once the ring has closed: until then part of the slice is still to grow.
                    .overlay { WoodSheen(rings: tree.rings, shape: shape).opacity(settled || reduceMotion ? 1 : 0) }
                    .animation(.easeInOut(duration: 1.2), value: settled)
                    .frame(maxWidth: 220, maxHeight: 220)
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
                Text(summary.completed ? "A ring has grown" : "Sit ended")
                    .font(.title.weight(.light))
                    .fontDesign(.serif)
                Text(details)
                    .foregroundStyle(.secondary)
                if let milestone {
                    Text(milestone)
                        .font(.callout)
                        .italic()
                        .fontDesign(.serif)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .opacity(settled || reduceMotion ? 1 : 0)
                        .animation(.easeInOut(duration: 1.2), value: settled)
                }
                ReturnsLine(returns: summary.returns, marks: marks, growth: growth)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            if summary.asksMood {
                mood
            }
            if summary.completed && summary.mode.pattern() != nil && summary.extraMinutes * 60 < 1 {
                Text("Let your breath find its own pace again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let pauses = Format.pauses(summary.pauses) {
                Text(pauses)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if summary.endedAtOvertimeLimit {
                Text("Sat \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, so the sit ended on its own and was kept.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            if summary.endedWhilePaused {
                Text(summary.saved ? "Paused for 30 minutes, so the sit ended on its own and was kept."
                                   : "Paused for 30 minutes, so the sit ended on its own.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            if !summary.saved {
                Text("Too short to keep, so no ring grew.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            }
            .opacity(leaving == nil ? 1 : 0)
            Spacer(minLength: 12)
            VStack(spacing: 16) {
                if summary.canUndo {
                    Button("Undo sit", systemImage: "arrow.uturn.backward", action: onUndo)
                        .accessibilityHint("Removes this sit and its ring, for a sit started by mistake.")
                }
                Button("Done", action: done)
                    .buttonStyle(.bordered)
            }
            .padding(.bottom, 32)
            .opacity(leaving == nil ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            // The paper fades a little after the tree sets off, so the home screen comes up
            // around it as it lands.
            Palette.background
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
            guard !reduceMotion else {
                growth = 1
                glow = 0
                return
            }
            // Once the dawn has mostly come up, with the bell still ringing out.
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.easeInOut(duration: growSeconds)) { growth = 1 }
            try? await Task.sleep(for: .seconds(growSeconds))
            settled = true
            // A breath with the ring wide and closed, then it settles in among the others.
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(.easeInOut(duration: 1.8)) { emphasis = 0 }
            withAnimation(.easeOut(duration: 2.6)) { glow = 0 }
        }
    }

    /// The milestones this sit reached, each of which left a knot in the wood.
    private var milestone: String? {
        guard let knots = tree?.rings.last?.knots, !knots.isEmpty else { return nil }
        return knots.map(\.title).joined(separator: ". ") + ". A knot has formed in the wood."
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
            // The home screen's tree draws every ring at its true width.
            emphasis = 0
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
                .font(.headline)
            MoodScale(selection: summary.moodAfter, onSelect: onRate)
            if let before = summary.moodBefore {
                Text("Before: \(before.title.lowercased())")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
    }

    private var details: String {
        var parts = [summary.mode.title, duration]
        if summary.extraMinutes * 60 >= 1 {
            parts.append("\(Format.sitLength(seconds: summary.extraMinutes * 60)) extra")
        }
        if let breaths = summary.breaths {
            parts.append(Format.count(breaths, "breath"))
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
            case 0: Text("No returns marked. Noticing is the practice, so tap whenever you catch a drift.")
            case 1: Text("You came back once. That moment of noticing is the practice.")
            default:
                Text("You came back \(Text(Format.number(shown)).monospacedDigit()) times. Each one is the practice.")
            }
        }
        .contentTransition(.numericText(value: Double(shown)))
        .accessibilityLabel(Self.final(returns))
    }

    private static func final(_ returns: Int) -> String {
        switch returns {
        case 0: "No returns marked. Noticing is the practice, so tap whenever you catch a drift."
        case 1: "You came back once. That moment of noticing is the practice."
        default: "You came back \(Format.number(returns)) times. Each one is the practice."
        }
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
