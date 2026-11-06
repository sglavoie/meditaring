import SwiftUI

/// Begins a sit after a short hold, the wood filling with gold from the leading edge while the
/// finger stays down: a small ritual, and a stray brush while picking a length can't start one.
/// A quick tap says to hold. VoiceOver activates it at once, as any button.
struct HoldToBegin: View {
    let title: String
    let action: () -> Void
    @State private var filled = false
    @State private var pressing = false
    /// Shown for a moment after a tap too short to begin.
    @State private var hinting = false
    @State private var began = 0
    @State private var hintTask: Task<Void, Never>?

    static let holdSeconds = 0.55

    var body: some View {
        Text(hinting ? "Hold to begin" : title)
            .font(.title3.weight(.medium))
            .contentTransition(.opacity)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.accentColor)
                        Capsule()
                            .fill(MarkColor.gold.opacity(0.85))
                            .frame(width: filled ? proxy.size.width : 0)
                    }
                    .clipShape(Capsule())
                }
            }
            .scaleEffect(pressing ? 0.97 : 1)
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: Self.holdSeconds, maximumDistance: 40) {
                began += 1
                withAnimation(.easeOut(duration: 0.3)) {
                    filled = false
                    pressing = false
                }
                action()
            } onPressingChanged: { down in
                withAnimation(down ? .linear(duration: Self.holdSeconds) : .easeOut(duration: 0.25)) {
                    filled = down
                }
                withAnimation(.spring(duration: 0.25)) { pressing = down }
                if !down && !hinting { showHint() }
            }
            .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: began)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }

    /// Lifting before the hold completes also arrives here once it has begun, so the hint waits a
    /// moment and stays away if the sit is starting.
    private func showHint() {
        let count = began
        hintTask?.cancel()
        hintTask = Task {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled, began == count else { return }
            withAnimation(.easeInOut(duration: 0.2)) { hinting = true }
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.3)) { hinting = false }
        }
    }
}

#Preview {
    HoldToBegin(title: "Begin") {}.padding()
}
