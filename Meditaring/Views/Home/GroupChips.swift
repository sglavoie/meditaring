import SwiftUI

/// A tree's row of group chips, one per group. Tapping one highlights its rings and shows its stats;
/// tapping it again clears.
struct GroupChips: View {
    struct Item: Identifiable {
        let group: String
        let label: String
        /// The practice's mark, on the tree of all practice.
        let practice: SessionMode?
        var id: String { group }
    }

    let items: [Item]
    /// The group whose rings stand out, if any.
    let highlight: String?
    let toggle: (String) -> Void
    /// How wide the row is, so the chips can sit centred while they fit.
    @State private var rowWidth = 0.0
    /// How far above and below the chips their row still catches a sideways swipe.
    private static let chipCatch = 10.0

    var body: some View {
        let chips = HStack(spacing: 8) {
            ForEach(items) { item in
                GroupChip(label: item.label, practice: item.practice, isSelected: highlight == item.group) {
                    toggle(item.group)
                }
            }
        }
        // A sideways drag that starts on the row, in the gaps between its chips, or just above or
        // below them stays on the row instead of turning the page to the next practice. It's
        // always a scroll view that gives a little, even when the chips fit, so the drag still
        // answers with a bounce rather than nothing.
        ScrollView(.horizontal) {
            chips
                .padding(.vertical, Self.chipCatch)
                // Centred while they fit; they scroll edge to edge once they don't.
                .frame(minWidth: max(rowWidth - 40, 0))
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.always, axes: .horizontal)
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { rowWidth = $0 }
        .holdsPages()
        .padding(.horizontal, -20)
        .padding(.vertical, -Self.chipCatch)
    }
}

struct GroupChip: View {
    let label: String
    let practice: SessionMode?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let practice {
                    PracticeMark(mode: practice)
                        .frame(width: 14, height: 14)
                }
                Text(label)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .font(.sans(.footnote, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? Palette.accent.opacity(0.18) : Color(.secondarySystemFill)))
            .overlay(Capsule().strokeBorder(isSelected ? Palette.accent : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Shows every ring again." : "Highlights these rings and shows their totals.")
    }
}
