import SwiftUI

/// Seven steps from very unpleasant to very pleasant, rated with one tap.
struct MoodScale: View {
    let selection: Mood?
    let onSelect: (Mood) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(selection?.title ?? " ")
                .font(.sans(.subheadline, weight: .medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                ForEach(Mood.allCases) { mood in
                    Button { onSelect(mood) } label: {
                        // Larger toward each end, with more rings, so the middle reads as neutral.
                        MoodRings(rings: 1 + abs(mood.rawValue), selected: selection == mood)
                            .frame(width: size(for: mood), height: size(for: mood))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(mood.title)
                    .accessibilityAddTraits(selection == mood ? .isSelected : [])
                }
            }
            // Each end wraps under its own side once translated, rather than cutting into the other.
            HStack(alignment: .top) {
                Text("Very unpleasant")
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 16)
                Text("Very pleasant")
                    .multilineTextAlignment(.trailing)
            }
            .fixedSize(horizontal: false, vertical: true)
            .font(.sans(.caption))
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: selection)
        .accessibilityElement(children: .contain)
    }

    private func size(for mood: Mood) -> CGFloat {
        22 + CGFloat(abs(mood.rawValue)) * 5
    }
}

/// One step of the scale as a small cross-section: a ring or a few round a pith, in the app's
/// own language of growth. Chosen, it fills with moss and sends one ripple out, as a drop does.
private struct MoodRings: View {
    let rings: Int
    let selected: Bool
    @State private var ripple = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle().fill(selected ? Palette.accent : Color.primary.opacity(0.06))
                ForEach(0..<rings, id: \.self) { ring in
                    // Evenly spaced from the edge in towards a small pith.
                    let inset = side / 2 * Double(ring) / Double(rings + 1)
                    Circle()
                        .strokeBorder(selected ? Color.white.opacity(ring == 0 ? 0 : 0.4)
                                               : Color.primary.opacity(ring == 0 ? 0.35 : 0.2),
                                      lineWidth: 1)
                        .padding(inset)
                }
                Circle()
                    .fill(selected ? Color.white.opacity(0.55) : Color.primary.opacity(0.3))
                    .frame(width: max(2.5, side * 0.12), height: max(2.5, side * 0.12))
            }
            .frame(width: side, height: side)
            .background {
                Circle()
                    .strokeBorder(Palette.accent, lineWidth: 1.5)
                    .scaleEffect(ripple ? 2 : 1)
                    .opacity(ripple ? 0 : (selected ? 0.8 : 0))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .animation(Motion.respond, value: selected)
        .onChange(of: selected) { _, now in
            guard now, !reduceMotion else { return }
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) { ripple = false }
            withAnimation(.easeOut(duration: 0.9)) { ripple = true }
        }
    }
}

/// The rating stays here until the meditator begins the sit.
struct CheckInView: View {
    let session: SessionController
    @State private var selection: Mood?

    var body: some View {
        VStack(spacing: 28) {
            HStack {
                Spacer()
                Button("Cancel") { session.cancelCheckIn() }
            }
            ScrollView {
                VStack(spacing: 28) {
                    Text("How do you feel right now?")
                        .font(.serif(.title2, weight: .light))
                        .multilineTextAlignment(.center)
                    MoodScale(selection: selection) { selection = $0 }
                    Text("Tap a ring, then tap Begin. You'll be asked again after the sit.")
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .defaultScrollAnchor(.center, for: .alignment)
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 12) {
                Button {
                    session.checkedIn(selection)
                } label: {
                    Text("Begin").frame(maxWidth: .infinity)
                }
                .buttonStyle(.wood)
                .disabled(selection == nil)
                Button {
                    session.checkedIn(nil)
                } label: {
                    Text("Skip and begin").frame(maxWidth: .infinity)
                }
                .buttonStyle(.woodQuiet)
                .accessibilityHint("Begins the sit without rating how you feel.")
            }
            .controlWidth()
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.night.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
    }
}

#Preview {
    CheckInView(session: SessionController())
}
