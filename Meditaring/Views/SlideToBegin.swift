import SwiftUI

/// Begins a sit once the knob is slid to the far end, gold filling the wood behind it: a small,
/// quiet ritual that makes no sound, and a stray brush while picking a length can't start one.
/// Let go short of the end and the knob slides home; a tap nudges it to show which way it goes.
/// VoiceOver activates it at once, as any button.
struct SlideToBegin: View {
    /// What the slider does, as VoiceOver names the button: "Begin", "Begin day 3".
    let title: String
    /// What the track says, "Slide to begin": its own entry, as the language words it.
    let prompt: String
    let action: () -> Void

    /// The slider that begins a sit.
    init(action: @escaping () -> Void) {
        self.init(title: String(localized: "Begin", comment: "The slider that begins a sit, as VoiceOver names it"),
                  prompt: String(localized: "Slide to begin", comment: "The slider that begins a sit: the words along its track"),
                  action: action)
    }

    /// The slider that begins day `day` of the starting plan.
    init(planDay day: Int, action: @escaping () -> Void) {
        self.init(title: String(localized: "Begin day \(day)", comment: "The starting plan's slider, which begins its day's sit, as VoiceOver names it: 'Begin day 3'"),
                  prompt: String(localized: "Slide to begin day \(day)", comment: "The starting plan's slider, which begins its day's sit: the words along its track, 'Slide to begin day 3'"),
                  action: action)
    }

    init(title: String, prompt: String, action: @escaping () -> Void) {
        self.title = title
        self.prompt = prompt
        self.action = action
    }
    @State private var offset: CGFloat = 0
    @State private var dragging = false
    @State private var began = 0
    /// How many lines of grain the knob has crossed, each felt as a faint tick that firms up
    /// towards the end, so the thumb feels the wood it slides over.
    @State private var grain = 0
    @Environment(\.layoutDirection) private var layoutDirection
    #if DEBUG
    /// Bumped by `MEDITARING_DEBUG_TREE`'s `slide`: the knob slides itself to the end, as a thumb would.
    private var debugSlide = 0

    func debugSliding(_ count: Int) -> Self {
        var copy = self
        copy.debugSlide = count
        return copy
    }
    #endif

    /// Grows with the text, a little, so a large prompt still has a track to sit in.
    @ScaledMetric(relativeTo: .title3) private var scaledHeight: CGFloat = 56
    private var height: CGFloat { min(max(scaledHeight, 56), 76) }
    private static let inset: CGFloat = 4
    private var knob: CGFloat { height - Self.inset * 2 }
    /// How far along a release still counts as reaching the end.
    private static let completion: CGFloat = 0.92
    /// Lines of grain along the way.
    static let grainLines = 9

    /// A tick as the knob crosses a line going forward, firmer towards the end; none going back.
    private static func tick(from old: Int, to new: Int) -> SensoryFeedback? {
        guard new > old else { return nil }
        let intensity = 0.18 + 0.42 * Double(new) / Double(grainLines)
        return .impact(flexibility: .rigid, intensity: intensity)
    }

    /// The line of grain the knob is past, 0 at home.
    static func grainLine(progress: Double) -> Int {
        Int((min(max(progress, 0), 1) * Double(grainLines + 1)).rounded(.down)).clamped(0, grainLines)
    }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(proxy.size.width - knob - Self.inset * 2, 1)
            let progress = min(max(offset / travel, 0), 1)
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.accent)
                Capsule()
                    .fill(Palette.nowPale.opacity(0.85))
                    .frame(width: knob + Self.inset * 2 + offset)
                // The grain the gold fills, a faint line wherever the thumb feels a tick.
                GrainLines(travel: travel, filled: knob / 2 + Self.inset + offset)
                // Centred on the track while it fits; a longer prompt, once translated, takes the
                // room after the knob too, then a second line, then smaller type.
                ViewThatFits(in: .horizontal) {
                    promptText.padding(.horizontal, knob + Self.inset * 2)
                    promptText
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .padding(.leading, knob + Self.inset * 2)
                        .padding(.trailing, Self.inset * 4)
                }
                .opacity(1 - Double(progress) * 1.6)
                .frame(maxWidth: .infinity)
                Circle()
                    .fill(Palette.slideKnob)
                    .overlay {
                        Image(systemName: "chevron.forward")
                            .font(.sans(.title3, weight: .semibold))
                            .foregroundStyle(Palette.slideKnobInk)
                    }
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                    .scaleEffect(dragging ? 1.05 : 1)
                    .padding(Self.inset)
                    .offset(x: layoutDirection == .rightToLeft ? -offset : offset)
                    .gesture(drag(travel: travel))
            }
            .clipShape(Capsule())
            #if DEBUG
            .onChange(of: debugSlide) { slideItself(travel: travel) }
            #endif
        }
        .frame(height: height)
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.8), trigger: began)
        // Only going forward: sliding home is quiet.
        .sensoryFeedback(trigger: grain, Self.tick)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private var promptText: some View {
        Text(prompt)
            .font(.sans(.title3, weight: .medium))
            .foregroundStyle(Palette.onAccent)
            .multilineTextAlignment(.center)
            .lineLimit(1)
    }

    private func drag(travel: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !dragging { withAnimation(.spring(duration: 0.2)) { dragging = true } }
                let moved = layoutDirection == .rightToLeft ? -value.translation.width : value.translation.width
                offset = min(max(moved, 0), travel)
                grain = Self.grainLine(progress: offset / travel)
            }
            .onEnded { value in
                withAnimation(.spring(duration: 0.2)) { dragging = false }
                grain = 0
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

    #if DEBUG
    /// The knob taken to the end as a thumb takes it, the grain ticking as it goes, then let go.
    private func slideItself(travel: CGFloat) {
        let seconds = 0.9
        withAnimation(.spring(duration: 0.2)) { dragging = true }
        withAnimation(.easeInOut(duration: seconds)) { offset = travel }
        Task {
            for line in 1...Self.grainLines {
                try? await Task.sleep(for: .seconds(seconds / Double(Self.grainLines + 1)))
                grain = line
            }
            try? await Task.sleep(for: .seconds(seconds / Double(Self.grainLines + 1) + 0.15))
            withAnimation(.spring(duration: 0.2)) { dragging = false }
            grain = 0
            began += 1
            action()
            try? await Task.sleep(for: .milliseconds(600))
            offset = 0
        }
    }
    #endif

    /// A tap shows the way: the knob leans forward and settles back.
    private func nudge() {
        withAnimation(.easeOut(duration: 0.18)) { offset = 28 }
        Task {
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(.spring(duration: 0.4, bounce: 0.45)) { offset = 0 }
        }
    }
}

/// The lines of grain under the slide, shown only where the gold has filled.
private struct GrainLines: View {
    let travel: CGFloat
    let filled: CGFloat
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let flipped = layoutDirection == .rightToLeft
        Canvas { context, size in
            let start = SlideToBeginMetrics.inset + SlideToBeginMetrics.knob / 2
            for line in 1...SlideToBegin.grainLines {
                let along = travel * CGFloat(line) / CGFloat(SlideToBegin.grainLines + 1)
                guard along <= filled else { continue }
                let x = flipped ? size.width - start - along : start + along
                var path = Path()
                path.move(to: CGPoint(x: x - 1.5, y: size.height * 0.22))
                path.addQuadCurve(to: CGPoint(x: x + 1, y: size.height * 0.78),
                                  control: CGPoint(x: x + 2.5, y: size.height * 0.5))
                context.stroke(path, with: .color(.white.opacity(0.22)), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The slide's measures, shared with what's drawn on it.
private enum SlideToBeginMetrics {
    static let inset: CGFloat = 4
    static let knob: CGFloat = 56 - inset * 2
}

private extension Int {
    func clamped(_ low: Int, _ high: Int) -> Int { Swift.min(Swift.max(self, low), high) }
}

#Preview {
    SlideToBegin {}.padding()
}
