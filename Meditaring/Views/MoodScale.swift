import SwiftUI

/// Seven steps from very unpleasant to very pleasant, rated with one tap.
struct MoodScale: View {
    let selection: Mood?
    let onSelect: (Mood) -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text(selection?.title ?? " ")
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                ForEach(Mood.allCases) { mood in
                    Button { onSelect(mood) } label: {
                        Circle()
                            .fill(selection == mood ? Palette.accent : Color.primary.opacity(0.08))
                            .overlay(Circle().strokeBorder(Color.primary.opacity(selection == mood ? 0 : 0.35),
                                                           lineWidth: 1))
                            // Larger toward each end, so the middle reads as neutral.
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
            .font(.caption)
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

/// Before a sit, on the sit screen's night: one tap says how you feel and begins.
struct CheckInView: View {
    let session: SessionController

    var body: some View {
        VStack(spacing: 28) {
            HStack {
                Spacer()
                Button("Cancel") { session.cancelCheckIn() }
            }
            Spacer()
            Text("How do you feel right now?")
                .font(.title2.weight(.light))
                .fontDesign(.serif)
                .multilineTextAlignment(.center)
            MoodScale(selection: nil) { session.checkedIn($0) }
            Text("Tapping one begins the sit. You'll be asked again after it.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
            Button {
                session.checkedIn(nil)
            } label: {
                Text("Skip and begin").frame(maxWidth: .infinity)
            }
            .buttonStyle(.woodQuiet)
            .accessibilityHint("Begins the sit without rating how you feel.")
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
