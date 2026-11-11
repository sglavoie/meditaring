import SwiftUI

/// The key to the wood, set like the plate in a field guide: a specimen tree above, and below it
/// each thing the wood can show, named and said in a line. Tapping one outlines it on the specimen
/// in ink and looks in close through a round lens, so it's seen on real wood rather than described.
struct TreeKeyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var specimen = SpecimenTree()
    @State private var picked: SpecimenTree.Feature.ID?
    @State private var viewport = TreeViewport()
    @State private var treeSize = CGSize.zero

    private var feature: SpecimenTree.Feature? {
        picked.flatMap { id in specimen.features.first { $0.id == id } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    plate
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(specimen.features) { feature in
                            entry(feature)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Palette.background.ignoresSafeArea())
            .wrappingInlineTitle(String(localized: "Reading the wood", comment: "The key to the wood: its title, and the tree menu's button that opens it"))
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    /// The specimen, seen whole or through the lens, and its label.
    private var plate: some View {
        VStack(spacing: 12) {
            TreeRingView(rings: specimen.data.rings, selected: feature?.ring.map { $0...$0 }, viewport: viewport,
                         shape: .all, lifelike: true, castsShadow: false, engraves: true)
                .background { LampPool() }
                // Close in, it's seen through a round lens, which opens out to the whole slice.
                .mask { Circle().scale(viewport.isIdentity ? 1.4 : 1) }
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 300)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { treeSize = $0 }
                .contentShape(Circle())
                .onTapGesture { pick(nil) }
                .accessibilityHidden(true)
                .padding(.top, 12)
            Text(feature.map { String(localized: "\($0.title), on a made-up tree", comment: "The tree's key, the caption under its made-up tree: the part of the wood picked, e.g. 'A knot, on a made-up tree'") }
                 ?? String(localized: "A made-up tree of all practice, two and a half years old", comment: "The tree's key, the caption under its made-up tree: nothing picked"))
                .font(.oldStyle(.footnote))
                .tracking(0.3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .contentTransition(.opacity)
                .animation(Motion.change, value: picked)
                .accessibilityHidden(true)
        }
    }

    private func entry(_ feature: SpecimenTree.Feature) -> some View {
        let isPicked = picked == feature.id
        return Button {
            pick(isPicked ? nil : feature.id)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(feature.title)
                        .font(.headline)
                        .fontDesign(.serif)
                    if feature.id == .woods {
                        woods
                    }
                }
                Text(feature.text)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .background {
                // Picked, the entry is marked as the ring is: in ink on paper, not in moss or gold.
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isPicked ? Palette.surface : .clear)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(isPicked ? Palette.pickInk.opacity(0.35) : .clear, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(feature.ring == nil)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
        .accessibilityHint(feature.ring == nil ? "" : "Shows it on the tree.")
    }

    /// Each practice's mark in its own wood.
    private var woods: some View {
        HStack(spacing: 4) {
            ForEach(SessionMode.allCases, id: \.self) { mode in
                PracticeMark(mode: mode).frame(width: 14, height: 14)
            }
        }
        .accessibilityHidden(true)
    }

    /// Outlines a feature's ring and looks in close on it; nil looks at the whole tree again.
    private func pick(_ id: SpecimenTree.Feature.ID?) {
        picked = id
        var next = TreeViewport()
        if let feature, let ring = feature.ring, treeSize.width > 0,
           let point = TreeRingView.point(onRing: ring, fraction: feature.fraction, in: treeSize,
                                          rings: specimen.data.rings, shape: .all) {
            // Brings the point to the middle of the lens: on screen it lands at c + offset + (p − c) × zoom.
            let center = CGPoint(x: treeSize.width / 2, y: treeSize.height / 2)
            next.zoom = feature.zoom
            next.offset = CGSize(width: -(point.x - center.x) * feature.zoom, height: -(point.y - center.y) * feature.zoom)
        }
        if reduceMotion { viewport = next } else { withAnimation(.easeInOut(duration: 0.9)) { viewport = next } }
    }
}
