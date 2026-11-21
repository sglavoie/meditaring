import SwiftUI
import UIKit

/// The slice as a thing lying on the page rather than a picture of one: its edge shows below the
/// cut face, a little thicker on the side the eye has moved towards as the phone leans, and its
/// shadow falls away from wherever the light is, long and to the side in the morning and evening,
/// short and under it at noon. Reduce Motion keeps the edge and the shadow, only still.
struct SliceDepth: ViewModifier {
    let rings: [TreeRing]
    let shape: TrunkShape
    /// Room the tree leaves outside its bark for today's ring, waiting, as `TreeRingView.waiting`.
    let reserve: Double
    /// How far the light has gone down as a sit begins, 0 to 1: the shadow goes with it.
    let sunset: Double
    @Environment(\.woodLightFollowsTilt) private var follows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @State private var following = false
    @State private var side = 0.0

    private var live: Bool { follows && !reduceMotion && scenePhase == .active }

    func body(content: Content) -> some View {
        // Read here, so each change of lean redraws the edge and moves the shadow.
        let lean = following ? TiltLight.shared.lean : .zero
        let edge = Self.edge(lean: lean, side: side)
        let shadow = Self.shadow(from: colorScheme == .dark ? (x: 0.34, y: 0.28) : { let s = DayLight.source(); return (s.x, s.y) }(),
                                 lean: lean, side: side)
        content
            .background {
                SliceRim(rings: rings, shape: shape, reserve: reserve, edge: edge)
                    .animation(Motion.change, value: reserve)
            }
            .shadow(color: Wood.bark.opacity(shadow.opacity * (1 - min(max(sunset, 0), 1))),
                    radius: shadow.radius, x: shadow.offset.width, y: shadow.offset.height)
            .onGeometryChange(for: Double.self) { min($0.size.width, $0.size.height) } action: { side = $0 }
            .onChange(of: live, initial: true) { _, live in follow(live) }
            .onDisappear { follow(false) }
    }

    /// Where the slice's edge shows past its face, in points: always a little below, as a slice on
    /// a table is seen from a little in front; more of the side the eye has moved towards as the
    /// phone leans. Tipping the right side down shows more of the left edge; tipping the top back,
    /// more of the near one.
    nonisolated static func edge(lean: CGPoint, side: Double) -> CGSize {
        let depth = side * 0.022
        return CGSize(width: -lean.x * side * 0.016,
                      height: max(depth * 0.4, depth + lean.y * side * 0.014))
    }

    /// The shadow on the page, cast away from the light: `light` is where it falls from, as a
    /// fraction of the slice's width and height from the top left (`DayLight.source`). A low sun
    /// casts it long and soft; a high one short and under the slice. It drifts a little with the
    /// lean, since the slice stands off the page.
    nonisolated static func shadow(from light: (x: Double, y: Double), lean: CGPoint, side: Double)
        -> (offset: CGSize, radius: Double, opacity: Double) {
        let away = (x: 0.5 - light.x, y: 0.5 - light.y)
        let length = max((away.x * away.x + away.y * away.y).squareRoot(), 0.001)
        // 0 with the light straight over the slice, 1 with it on the horizon at a side.
        let low = min(length / 0.4, 1)
        let reach = side * (0.02 + 0.045 * low)
        let drift = side * 0.012
        return (offset: CGSize(width: away.x / length * reach - lean.x * drift,
                               height: away.y / length * reach + lean.y * drift),
                radius: side * (0.035 + 0.02 * low),
                opacity: 0.34 - 0.08 * low)
    }

    private func follow(_ on: Bool) {
        guard on != following else { return }
        following = on
        on ? TiltLight.shared.retain() : TiltLight.shared.release()
    }
}

/// The slice's edge: the bark seen from the side, drawn as the outline swept from the face to
/// where the edge shows, darkest furthest from the light, with a pale lip where it meets the face.
struct SliceRim: View, @MainActor Animatable {
    let rings: [TreeRing]
    let shape: TrunkShape
    var reserve: Double
    let edge: CGSize

    var animatableData: Double {
        get { reserve }
        set { reserve = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let outline = TreeRingView.outline(in: size, rings: rings, shape: shape, reserve: reserve)
            guard outline.boundingRect.width > 1 else { return }
            let reach = (edge.width * edge.width + edge.height * edge.height).squareRoot()
            let steps = max(2, Int(reach.rounded(.up)) * 2)
            let bounds = outline.boundingRect
            // The bark's side, rough and dark, a shade lighter near the face where the cut catches the light.
            let shading = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Wood.bark.mix(with: .white, by: 0.08), Wood.bark.mix(with: .black, by: 0.35)]),
                startPoint: CGPoint(x: bounds.midX - edge.width * 4, y: bounds.midY - edge.height * 4),
                endPoint: CGPoint(x: bounds.midX + edge.width * 6, y: bounds.maxY + edge.height))
            for step in (1...steps).reversed() {
                let t = Double(step) / Double(steps)
                context.fill(outline.offsetBy(dx: edge.width * t, dy: edge.height * t), with: shading)
            }
            // Where the side meets the face: a hairline of light along the cut.
            context.stroke(outline.offsetBy(dx: edge.width * 0.25, dy: edge.height * 0.25),
                           with: .color(.white.opacity(0.10)), lineWidth: 0.6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Running a finger over the slice: a tick as it crosses each ring, firmer for a month or a year
/// than for one sit and faint over a break, and a soft knock as it comes over the bark onto the
/// wood or off it again. Nothing on a device that can't tap.
@MainActor
final class RingFeel {
    /// Where the finger is: on a ring, on the wood with no ring under it (the pith), or off the slice.
    enum Spot: Equatable {
        case ring(Int)
        case pith
        case off
    }

    private let grain = UIImpactFeedbackGenerator(style: .rigid)
    private let bark = UIImpactFeedbackGenerator(style: .soft)
    private var spot: Spot?
    private var lastTick = Date.distantPast
    /// Closer ticks than this blur into a buzz, so a quick stroke over thin rings ticks at most this often.
    private static let leastGap = 0.022

    /// The finger has moved to `spot`, over `rings`.
    func feel(_ spot: Spot, rings: [TreeRing]) {
        defer { self.spot = spot }
        guard let previous = self.spot else {
            grain.prepare()
            bark.prepare()
            return
        }
        guard spot != previous else { return }
        let now = Date.now
        guard now.timeIntervalSince(lastTick) >= Self.leastGap else { return }
        lastTick = now
        switch (previous, spot) {
        case (.off, _), (_, .off):
            bark.impactOccurred(intensity: 0.75)
        case (_, .ring(let index)) where rings.indices.contains(index):
            grain.impactOccurred(intensity: Self.intensity(of: rings[index]))
        default:
            grain.impactOccurred(intensity: 0.3)
        }
    }

    func end() { spot = nil }

    /// How firmly a ring is felt: the wider the stretch of time it holds, the firmer.
    nonisolated static func intensity(of ring: TreeRing) -> Double {
        guard ring.kind == .growth else { return 0.18 }
        return switch ring.span {
        case .sit: 0.38
        case .month: 0.55
        case .year: 0.7
        }
    }
}
