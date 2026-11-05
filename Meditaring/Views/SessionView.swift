import SwiftUI

/// Deliberately almost nothing: a black screen (OLED pixels off) that's one big catch button.
/// It's built to be used with eyes closed; sound and haptics carry the breath.
struct SessionView: View {
    let session: SessionController
    @AppStorage(SessionView.showHintKey) private var showHint = true
    /// The text starts brighter so it can be read while settling in, then fades to its resting dimness.
    @State private var dimmed = false

    /// `@AppStorage` key for showing the "tap anywhere / hold to end" hint during a sit.
    static let showHintKey = "showSessionHint"
    /// How long the text stays at full brightness before fading.
    private static let brightSeconds: Double = 5

    var body: some View {
        switch session.stage {
        case .finished(let summary):
            SummaryView(summary: summary, onUndo: session.undo, onDone: session.dismissSummary)
                .shakeToUndoSit(session: session) { true }
        case .idle, .running:
            running
        }
    }

    private var running: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack {
                Spacer()
                Text(prompt)
                    .font(.title2.weight(.light))
                    .foregroundStyle(.white.opacity(dimmed ? 0.22 : 0.6))
                    .animation(.easeInOut(duration: 0.6), value: session.moment.phase)
                Spacer()
                if showHint {
                    Text("Tap anywhere when you notice you've drifted\nHold to end")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(dimmed ? 0.12 : 0.45))
                        .padding(.bottom, 24)
                }
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(Self.brightSeconds))
            withAnimation(.easeInOut(duration: 2)) { dimmed = true }
        }
        .contentShape(Rectangle())
        .onTapGesture { session.markCatch() }
        .onLongPressGesture(minimumDuration: 1.5) { session.end() }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityElement()
        .accessibilityLabel("Meditation in progress. \(prompt)")
        .accessibilityHint("Double-tap when you notice your mind has wandered.")
        .accessibilityAddTraits(.allowsDirectInteraction)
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
        case .finished: ""
        }
    }
}
