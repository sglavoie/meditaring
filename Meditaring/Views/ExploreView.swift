import SwiftUI

/// One tree up close, for looking into what it holds: pinch to zoom in and drag to move about,
/// drag across it (or hold, once zoomed) for a magnifier that picks out the ring under the finger,
/// and step ring by ring with the arrows. Each ring stands alone here, sit by sit, and says more
/// than its label on the home screen does.
struct ExploreView: View {
    let scope: TreeScope
    let data: TreeData
    let sits: [Sit]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var viewport = TreeViewport()
    /// The viewport as a pinch or drag began, which the gesture's change is measured from.
    @State private var gestureStart: TreeViewport?
    @State private var selected: Int?
    /// How far round the tree the ring was picked, so stepping stays at the same spot.
    @State private var fraction = 0.6
    @State private var treeSize = CGSize.zero
    /// Where the finger is while the magnifier is out.
    @State private var loupe: CGPoint?
    /// Plays a sit's returns back as the tune its summary played.
    @State private var chime = ReturnChime()
    /// The ring whose tune is playing, while it plays.
    @State private var playing: Int?

    /// How much more the magnifier enlarges than the tree beneath it.
    static let loupeZoom = 4.0
    static let loupeDiameter = 132.0

    private var shape: TrunkShape { .of(scope.mode) }

    private var ring: TreeRing? {
        selected.flatMap { data.rings.indices.contains($0) ? data.rings[$0] : nil }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                treeArea
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                details
            }
            .background(Palette.background.ignoresSafeArea())
            .navigationTitle(scope.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !viewport.isIdentity {
                        Button("Zoom out", systemImage: "arrow.down.right.and.arrow.up.left") { zoom(to: TreeViewport()) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
        .onChange(of: selected) { stopTune() }
        .onDisappear { stopTune() }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: DebugTree.step)) { note in
            guard let step = note.object as? DebugTree.Step else { return }
            let point = selected.flatMap {
                TreeRingView.point(onRing: $0, fraction: fraction, in: treeSize, rings: data.rings, shape: shape, viewport: viewport)
            }
            switch step {
            case .select(let fromOutside): selected = max(0, data.rings.count - 1 - fromOutside)
            case .zoom(let level): zoom(to: viewport.zoomed(to: level, about: point ?? CGPoint(x: treeSize.width / 2, y: treeSize.height / 2), in: treeSize))
            case .loupe: loupe = point
            case .replay, .highlight, .page, .explore: break
            }
        }
        #endif
    }

    // MARK: The tree

    private var treeArea: some View {
        TreeRingView(rings: data.rings, selected: selected.map { $0...$0 }, viewport: viewport, shape: shape,
                     lifelike: true, castsShadow: false, engraves: true)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { treeSize = $0 }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
            .gesture(taps)
            .gesture(drags)
            .simultaneousGesture(pinch)
            .overlay { if let loupe { magnifier(at: loupe) } }
            .accessibilityElement()
            .accessibilityLabel("\(scope.title), up close")
            .accessibilityValue(ring.map { $0.describe() } ?? String(localized: "No ring picked.", comment: "VoiceOver, Explore: the tree's value while no ring is picked"))
            .accessibilityHint("Swipe up or down to go through it ring by ring.")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
    }

    /// A tap picks the ring under it, or the nearest within a fingertip; tapping it again lets
    /// go. A double tap zooms in on the spot, or back out.
    private var taps: some Gesture {
        SpatialTapGesture(count: 2).onEnded { value in
            zoom(to: viewport.zoom > 1.5 ? TreeViewport()
                 : viewport.zoomed(to: 4, about: value.location, in: treeSize))
        }
        .exclusively(before: SpatialTapGesture().onEnded { value in
            let index = TreeRingView.ring(at: value.location, in: treeSize, rings: data.rings, shape: shape,
                                          viewport: viewport, tolerance: 12)
            selected = index == selected ? nil : index
            fraction = TreeRingView.fraction(at: value.location, in: treeSize, viewport: viewport)
        })
    }

    /// Holding still a moment brings out the magnifier at any zoom; otherwise a drag moves a
    /// zoomed tree about, and on the whole tree, with nothing to move, brings out the magnifier.
    private var drags: some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                if case .second(true, let drag?) = value { magnify(at: drag.location) }
            }
            .onEnded { _ in loupe = nil }
            .exclusively(before: DragGesture(minimumDistance: 4)
                .onChanged { drag in
                    if viewport.zoom > 1.01 {
                        let start = gestureStart ?? viewport
                        gestureStart = start
                        viewport = start.moved(by: drag.translation, in: treeSize)
                    } else {
                        magnify(at: drag.location)
                    }
                }
                .onEnded { _ in
                    gestureStart = nil
                    loupe = nil
                })
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                loupe = nil
                let start = gestureStart ?? viewport
                gestureStart = start
                viewport = start.zoomed(to: start.zoom * value.magnification, about: value.startLocation, in: treeSize)
            }
            .onEnded { _ in gestureStart = nil }
    }

    /// The magnifier follows the finger and picks out the ring beneath it.
    private func magnify(at location: CGPoint) {
        loupe = location
        let index = TreeRingView.ring(at: location, in: treeSize, rings: data.rings, shape: shape, viewport: viewport)
        if let index { selected = index }
        fraction = TreeRingView.fraction(at: location, in: treeSize, viewport: viewport)
    }

    /// A round lens just above the finger (below it near the top), showing the tree under the
    /// finger several times larger, with a fine cross at its centre.
    private func magnifier(at finger: CGPoint) -> some View {
        let d = Self.loupeDiameter
        let size = CGSize(width: d, height: d)
        let above = finger.y - d * 0.5 - 70 > -40
        let place = CGPoint(x: min(max(finger.x, d / 2), treeSize.width - d / 2),
                            y: above ? finger.y - d * 0.5 - 50 : finger.y + d * 0.5 + 50)
        let lens = TreeRingView(rings: data.rings, selected: selected.map { $0...$0 },
                                viewport: loupeViewport(finger: finger, size: size), shape: shape,
                                lifelike: true, castsShadow: false, engraves: true)
        return lens
            .frame(width: d, height: d)
            .background(Palette.surface)
            .clipShape(Circle())
            .overlay {
                ZStack {
                    Rectangle().frame(width: 1, height: 14)
                    Rectangle().frame(width: 14, height: 1)
                }
                .foregroundStyle(Palette.pickInk.opacity(0.9))
            }
            .overlay(Circle().strokeBorder(Wood.bark.opacity(0.7), lineWidth: 2))
            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
            .position(place)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// What the lens shows: the tree as it lies under the finger, `loupeZoom` times larger,
    /// centred in a lens of `size`.
    private func loupeViewport(finger: CGPoint, size: CGSize) -> TreeViewport {
        let full = TreeRingView.scale(size: treeSize, rings: data.rings, shape: shape)
        let small = TreeRingView.scale(size: size, rings: data.rings, shape: shape)
        guard full > 0, small > 0 else { return TreeViewport() }
        let held = viewport.toTree(finger, in: treeSize)
        let zoom = viewport.zoom * Self.loupeZoom * full / small
        // The same point of the tree, as the lens would draw it before zooming in.
        let x = (held.x - treeSize.width / 2) * small / full, y = (held.y - treeSize.height / 2) * small / full
        return TreeViewport(zoom: zoom, offset: CGSize(width: -x * zoom, height: -y * zoom))
    }

    private func zoom(to next: TreeViewport) {
        if reduceMotion { viewport = next } else { withAnimation(Motion.change) { viewport = next } }
    }

    // MARK: Stepping

    private func canStep(_ steps: Int) -> Bool {
        guard let selected else { return !data.rings.isEmpty }
        return RingSelection.step(from: selected...selected, by: steps, in: data.rings, byDay: false) != selected...selected
    }

    /// The ring further in (negative) or out (positive); the newest with none picked. A zoomed
    /// tree moves to keep it in sight.
    private func step(_ steps: Int) {
        guard let next = RingSelection.step(from: selected.map { $0...$0 }, by: steps, in: data.rings, byDay: false)
        else { return }
        selected = next.lowerBound
        guard viewport.zoom > 1.01,
              let point = TreeRingView.point(onRing: next.lowerBound, fraction: fraction, in: treeSize,
                                             rings: data.rings, shape: shape)
        else { return }
        let onScreen = viewport.toScreen(point, in: treeSize)
        let margin = 40.0
        if onScreen.x < margin || onScreen.y < margin
            || onScreen.x > treeSize.width - margin || onScreen.y > treeSize.height - margin {
            zoom(to: viewport.centred(on: point, in: treeSize))
        }
    }

    // MARK: Details

    private var details: some View {
        VStack(spacing: 12) {
            stepper
            ScrollView {
                if let ring {
                    factSheet(RingFacts(ring: ring, sit: sit(for: ring), label: label))
                } else {
                    Text("Tap a ring to see what it holds. Drag across the tree for a magnifier, or hold once you've zoomed in. Pinch or double-tap to zoom.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var stepper: some View {
        HStack {
            Button("Further in", systemImage: "chevron.left") { step(-1) }
                .disabled(!canStep(-1))
            Spacer()
            Text(position)
                .font(.oldStyle(.footnote))
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            Spacer()
            Button("Further out", systemImage: "chevron.right") { step(1) }
                .labelStyle(TrailingIconLabel())
                .disabled(!canStep(1))
        }
        .buttonStyle(.woodQuietSmall)
    }

    /// "Ring 34 of 80, counting out from the pith."
    private var position: String {
        guard let selected else { return Format.count(data.rings.count, .ring) }
        return String(localized: "Ring \(selected + 1) of \(data.rings.count)", comment: "Explore, the caption above a picked ring: its place counting out from the pith, e.g. 'Ring 34 of 80'")
    }

    private func factSheet(_ facts: RingFacts) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(facts.title)
                .font(.title3.weight(.medium))
                .fontDesign(.serif)
            if !facts.note.isEmpty {
                Text("\u{201C}\(facts.note)\u{201D}", comment: "The meditator's own words, in the language's quotation marks: a carved word or a reason to sit")
                    .font(.body.italic())
                    .fontDesign(.serif)
            }
            VStack(spacing: 6) {
                ForEach(Array(facts.facts.enumerated()), id: \.offset) { _, fact in
                    HStack(alignment: .firstTextBaseline) {
                        Text(fact.name).foregroundStyle(.secondary)
                        Spacer(minLength: 12)
                        Text(fact.value).multilineTextAlignment(.trailing).monospacedDigit()
                    }
                    .font(.callout)
                    .accessibilityElement(children: .combine)
                }
            }
            ForEach(facts.milestones, id: \.self) { milestone in
                Label(milestone, systemImage: "seal")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if let ring, ring.span == .sit, ring.kind == .growth, !ring.marks.isEmpty, let selected {
                Button {
                    playTune(of: ring, at: selected)
                } label: {
                    Label(playing == selected ? "Playing its returns" : "Hear its returns",
                          systemImage: playing == selected ? "speaker.wave.2.fill" : "music.note")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.woodQuietSmall)
                .padding(.top, 4)
                .accessibilityHint("Plays this sit's returns back as notes, a step higher each time, as its summary did.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.surface))
        .padding(.bottom, 24)
    }

    /// Each return of the ring as a note, a step higher than the last, then home.
    private func playTune(of ring: TreeRing, at index: Int) {
        chime.playTune(ring.marks)
        playing = index
        let seconds = ReturnChime.tuneSeconds(returns: ring.marks.count) + 1.5
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            if playing == index { playing = nil }
        }
    }

    private func stopTune() {
        chime.stopTune()
        playing = nil
    }

    /// The sit behind a sit ring: the one that began when the ring did.
    private func sit(for ring: TreeRing) -> SitSnapshot? {
        guard ring.span == .sit, ring.kind == .growth, let start = ring.start else { return nil }
        return sits.first { $0.startedAt == start }?.snapshot
    }

    /// A group named as its chip names it: a practice on the tree of all practice, a timing on a practice's own.
    private func label(for group: String) -> String? {
        switch scope.mode {
        case nil: SessionMode(rawValue: group)?.title
        case let mode?: mode.timingLabel(group)
        }
    }
}

/// The icon after the title, for an arrow that points onward.
private struct TrailingIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.title
            configuration.icon
        }
    }
}
