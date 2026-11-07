import SwiftUI

/// Begins a sit once the knob is slid to the far end, gold filling the wood behind it: a small,
/// quiet ritual that makes no sound, and a stray brush while picking a length can't start one.
/// Let go short of the end and the knob slides home; a tap nudges it to show which way it goes.
/// VoiceOver activates it at once, as any button.
struct SlideToBegin: View {
    let title: String
    let action: () -> Void
    @State private var offset: CGFloat = 0
    @State private var dragging = false
    @State private var began = 0
    @Environment(\.layoutDirection) private var layoutDirection

    private static let height: CGFloat = 56
    private static let inset: CGFloat = 4
    private static var knob: CGFloat { height - inset * 2 }
    /// How far along a release still counts as reaching the end.
    private static let completion: CGFloat = 0.92

    /// "Begin" reads as "Slide to begin", "Begin day 3" as "Slide to begin day 3".
    private var prompt: String { "Slide to " + title.prefix(1).lowercased() + title.dropFirst() }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(proxy.size.width - Self.knob - Self.inset * 2, 1)
            let progress = min(max(offset / travel, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.accentColor)
                Capsule()
                    .fill(MarkColor.gold.opacity(0.85))
                    .frame(width: Self.knob + Self.inset * 2 + offset)
                Text(prompt)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .opacity(1 - Double(progress) * 1.6)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Self.knob + Self.inset * 2)
                Circle()
                    .fill(.white)
                    .overlay {
                        Image(systemName: "chevron.forward")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                    .frame(width: Self.knob, height: Self.knob)
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                    .scaleEffect(dragging ? 1.05 : 1)
                    .padding(Self.inset)
                    .offset(x: layoutDirection == .rightToLeft ? -offset : offset)
                    .gesture(drag(travel: travel))
            }
            .clipShape(Capsule())
        }
        .frame(height: Self.height)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: began)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private func drag(travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging { withAnimation(.spring(duration: 0.2)) { dragging = true } }
                let moved = layoutDirection == .rightToLeft ? -value.translation.width : value.translation.width
                offset = min(max(moved, 0), travel)
            }
            .onEnded { value in
                withAnimation(.spring(duration: 0.2)) { dragging = false }
                if offset >= travel * Self.completion {
                    withAnimation(.easeOut(duration: 0.12)) { offset = travel }
                    began += 1
                    action()
                    // Home again for next time, once the sit has taken the screen.
                    Task {
                        try? await Task.sleep(for: .milliseconds(600))
                        offset = 0
                    }
                } else if abs(value.translation.width) < 4 {
                    nudge()
                } else {
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { offset = 0 }
                }
            }
    }

    /// A tap shows the way: the knob leans forward and settles back.
    private func nudge() {
        withAnimation(.easeOut(duration: 0.18)) { offset = 28 }
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(.spring(duration: 0.4, bounce: 0.45)) { offset = 0 }
        }
    }
}

#Preview {
    SlideToBegin(title: "Begin") {}.padding()
}
