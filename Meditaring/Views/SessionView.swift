import SwiftUI

/// Deliberately almost nothing: a black screen (OLED pixels off) that's one big catch button.
/// It's built to be used with eyes closed; sound and haptics carry the breath.
struct SessionView: View {
    let session: SessionController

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
                    .foregroundStyle(.white.opacity(0.22))
                    .animation(.easeInOut(duration: 0.6), value: session.moment.phase)
                Spacer()
                Text("Tap anywhere when you notice you've drifted\nHold to end")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.12))
                    .padding(.bottom, 24)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { session.markCatch() }
        .onLongPressGesture(minimumDuration: 1.5) { session.end() }
        .sensoryFeedback(trigger: session.moment.phase) { _, phase in
            switch phase {
            case .inhale: .impact(weight: .medium, intensity: 0.6)
            case .topUp: .impact(weight: .light, intensity: 0.5)
            case .holdIn, .holdOut: .impact(weight: .light, intensity: 0.3)
            case .exhale: .impact(flexibility: .soft, intensity: 0.4)
            case .settling, .open, .finished: nil
            }
        }
        .sensoryFeedback(.success, trigger: session.catchCount)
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
