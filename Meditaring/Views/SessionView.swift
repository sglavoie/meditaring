import SwiftUI

/// Deliberately almost nothing: a black screen (OLED pixels off) that's one big catch button.
/// It's built to be used with eyes closed; sound and haptics carry the breath. A two-finger tap
/// pauses, and ending a sit early is done from the paused screen.
struct SessionView: View {
    let session: SessionController
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    /// The text starts bright so it can be read while settling in, then fades to its resting level.
    @State private var dimmed = false

    var body: some View {
        switch session.stage {
        case .finished(let summary):
            SummaryView(summary: summary, onUndo: session.undo, onDone: session.dismissSummary)
                .shakeToUndoSit(session: session) { true }
        case .paused(let cause):
            PausedView(session: session, cause: cause)
        case .idle, .running:
            running
        }
    }

    private var running: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            SitScreenText(
                prompt: prompt,
                showHint: showHint,
                promptOpacity: promptOpacity,
                hintOpacity: dimmed && dims ? SitTextBrightness.hint(forPrompt: level) : SitTextBrightness.brightHint
            )
            .animation(.easeInOut(duration: 0.6), value: session.moment.phase)
            SitTouchSurface(onTap: session.markCatch, onTwoFingerTap: { session.pause() })
                .ignoresSafeArea()
        }
        .task {
            try? await Task.sleep(for: .seconds(SitTextBrightness.brightSeconds))
            withAnimation(.easeInOut(duration: 2)) { dimmed = true }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityElement()
        .accessibilityLabel("Meditation in progress. \(prompt)")
        .accessibilityHint("Tap when you notice your mind has wandered. Tap with two fingers to pause.")
        .accessibilityAddTraits(.allowsDirectInteraction)
        .accessibilityAction(.magicTap) { session.pause() }
        .accessibilityAction(.escape) { session.pause() }
    }

    private var promptOpacity: Double {
        dimmed && dims ? level : SitTextBrightness.brightPrompt
    }

    private var prompt: String {
        switch session.moment.phase {
        case .settling: "settle in, close your eyes"
        case .open: "breathe naturally"
        case .inhale: "in through the nose"
        case .topUp: "a little more"
        case .holdIn: "hold"
        case .holdOut: "rest, empty"
        case .exhale: "slowly out"
        case .overtime: "time is up, stay as long as you like"
        case .finished: ""
        }
    }
}
