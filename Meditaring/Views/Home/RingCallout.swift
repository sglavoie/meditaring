import SwiftUI

/// What a tapped ring holds, in a small label beside the spot, above it unless that would run off the top.
/// Arrows either side step to the day before or after.
struct RingCallout: View {
    let text: String
    let point: CGPoint
    let area: CGSize
    let older: (() -> Void)?
    let newer: (() -> Void)?

    var body: some View {
        CalloutPlacement(point: point) {
            HStack(spacing: 2) {
                arrow("Further in", systemImage: "chevron.backward", action: older)
                Text(text)
                    .font(.sans(.footnote))
                    .multilineTextAlignment(.center)
                    .fixedSize()
                arrow("Further out", systemImage: "chevron.forward", action: newer)
            }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.surface)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                }
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.pickInk.opacity(0.35), lineWidth: 1))
            Circle()
                .strokeBorder(Palette.pickInk.opacity(0.9), lineWidth: 2)
                .background(Circle().fill(Palette.pickPaper.opacity(0.85)))
                .frame(width: 14, height: 14)
                .allowsHitTesting(false)
        }
        .frame(width: area.width, height: area.height)
    }

    /// An arrow wide enough for a thumb, faded where there's nowhere further to go.
    private func arrow(_ title: LocalizedStringKey, systemImage: String, action: (() -> Void)?) -> some View {
        Button(title, systemImage: systemImage) { action?() }
            .labelStyle(.iconOnly)
            .font(.sans(.footnote, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 34, height: 38)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .disabled(action == nil)
            .opacity(action == nil ? 0.3 : 1)
    }
}

/// Puts the label just above the point (below, near the top), kept within the tree's width give
/// or take a little, and the marker on the point itself.
struct CalloutPlacement: Layout {
    var point: CGPoint

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let size = label.sizeThatFits(.unspecified)
        let above = point.y - size.height - 22 > -bounds.height * 0.1
        // Kept within the tree's width, give or take a little; a label wider than the tree, as on a
        // small one, centres on it instead, where clamping both ways would push it off one side.
        let x = size.width > bounds.width + 16 ? bounds.width / 2
            : min(max(point.x, size.width / 2 - 8), bounds.width - size.width / 2 + 8)
        let y = above ? point.y - 18 - size.height / 2 : point.y + 18 + size.height / 2
        label.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), anchor: .center, proposal: ProposedViewSize(size))
        if subviews.count > 1 {
            subviews[1].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), anchor: .center,
                              proposal: .unspecified)
        }
    }
}
