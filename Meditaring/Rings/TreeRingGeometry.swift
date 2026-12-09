import SwiftUI

/// How a tree is zoomed and moved while it's explored: points of the tree as normally drawn are
/// scaled by `zoom` about the frame's centre, then moved by `offset`.
struct TreeViewport: Equatable, Sendable {
    var zoom = 1.0
    var offset = CGSize.zero

    static let maxZoom = 12.0

    var isIdentity: Bool { zoom == 1 && offset == .zero }

    typealias AnimatableData = AnimatablePair<Double, AnimatablePair<Double, Double>>

    var animatableData: AnimatableData {
        get { AnimatablePair(zoom, AnimatablePair(offset.width, offset.height)) }
        set {
            zoom = newValue.first
            offset = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    func toScreen(_ p: CGPoint, in size: CGSize) -> CGPoint {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        return CGPoint(x: c.x + offset.width + (p.x - c.x) * zoom, y: c.y + offset.height + (p.y - c.y) * zoom)
    }

    func toTree(_ p: CGPoint, in size: CGSize) -> CGPoint {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        return CGPoint(x: c.x + (p.x - c.x - offset.width) / zoom, y: c.y + (p.y - c.y - offset.height) / zoom)
    }

    /// Zoomed to `zoom` (kept within 1...maxZoom) about a point on screen, which stays where it is.
    func zoomed(to zoom: Double, about anchor: CGPoint, in size: CGSize) -> TreeViewport {
        let zoom = min(max(zoom, 1), Self.maxZoom)
        let held = toTree(anchor, in: size)
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var next = TreeViewport(zoom: zoom, offset: .zero)
        next.offset = CGSize(width: anchor.x - c.x - (held.x - c.x) * zoom, height: anchor.y - c.y - (held.y - c.y) * zoom)
        return next.clamped(in: size)
    }

    /// Moved by a drag, kept so the tree never slides out of its frame.
    func moved(by translation: CGSize, in size: CGSize) -> TreeViewport {
        var next = self
        next.offset = CGSize(width: offset.width + translation.width, height: offset.height + translation.height)
        return next.clamped(in: size)
    }

    /// With the point of the tree `p` (as normally drawn) brought to the middle of the frame.
    func centred(on p: CGPoint, in size: CGSize) -> TreeViewport {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        var next = self
        next.offset = CGSize(width: -(p.x - c.x) * zoom, height: -(p.y - c.y) * zoom)
        return next.clamped(in: size)
    }

    /// The zoomed tree always covers its frame's middle: it can be moved as far as its whole growth,
    /// but never so far that its bark reaches the middle, so a ring near the bark can still be
    /// brought up above a panel at the foot. The slice is fitted to the frame's shorter side, so
    /// that's what it grows from, either way.
    func clamped(in size: CGSize) -> TreeViewport {
        var next = self
        let side = min(size.width, size.height)
        let limit = min(side / 2 * (zoom - 1) * 2, side / 2 * zoom * 0.95)
        let limitX = limit, limitY = limit
        next.offset = CGSize(width: min(max(offset.width, -limitX), limitX), height: min(max(offset.height, -limitY), limitY))
        return next
    }

    func apply(to context: inout GraphicsContext, in size: CGSize) {
        guard !isIdentity else { return }
        context.translateBy(x: size.width / 2 + offset.width, y: size.height / 2 + offset.height)
        context.scaleBy(x: zoom, y: zoom)
        context.translateBy(x: -size.width / 2, y: -size.height / 2)
    }
}

/// A count that a tree's fades and replays animate along: each change adds one, and the fraction
/// past the last whole number is how far that change has gone. Animating from one whole number
/// to the next always runs the change from its start, however it's interrupted.
enum RingClock {
    /// 0...1 through the change under way; 1 when none is.
    static func progress(_ clock: Double) -> Double {
        let fraction = clock - clock.rounded(.down)
        return fraction < 1e-6 ? 1 : fraction
    }
}

/// The tree's shared, slightly irregular outline, so rings stay roughly concentric like real wood.
struct Wobble {
    var shape: TrunkShape

    /// The furthest the outline strays from a circle, as a fraction of the radius.
    var maxShape: Double { shape.lobes.reduce(0.003) { $0 + abs($1.amplitude) } }

    func radius(_ r: Double, angle a: Double, seed: UInt64) -> Double {
        let outline = shape.lobes.reduce(0) { $0 + $1.amplitude * sin(Double($1.count) * a + $1.phase) }
        let ringPhase = Double(seed % 6283) / 1000
        return r * (1 + outline + 0.003 * sin(7 * a + ringPhase))
    }

    func point(center: CGPoint, radius r: Double, angle a: Double, seed: UInt64) -> CGPoint {
        let rr = radius(r, angle: a, seed: seed)
        return CGPoint(x: center.x + rr * cos(a), y: center.y + rr * sin(a))
    }

    /// Where a fraction of the way round falls, clockwise from twelve o'clock.
    func angle(_ fraction: Double) -> Double {
        -Double.pi / 2 + 2 * .pi * fraction
    }

    /// A pie slice from the centre, between two fractions of the way round.
    func wedge(center: CGPoint, radius r: Double, from start: Double, to end: Double, seed: UInt64) -> Path {
        var path = Path()
        path.move(to: center)
        let steps = max(2, Int(180 * (end - start)))
        for step in 0...steps {
            let fraction = start + (end - start) * Double(step) / Double(steps)
            path.addLine(to: point(center: center, radius: r, angle: angle(fraction), seed: seed))
        }
        path.closeSubpath()
        return path
    }

    /// Part of the outline, between two fractions of the way round.
    func arc(center: CGPoint, radius r: Double, from start: Double, to end: Double, seed: UInt64) -> Path {
        var path = Path()
        let steps = max(2, Int(180 * (end - start)))
        for step in 0...steps {
            let p = point(center: center, radius: r, angle: angle(start + (end - start) * Double(step) / Double(steps)), seed: seed)
            step == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        return path
    }

    /// A closed outline whose radius changes on the way round, given in points for each fraction.
    func path(center: CGPoint, seed: UInt64, steps: Int = 180, radius: (Double) -> Double) -> Path {
        var path = Path()
        for step in 0...steps {
            let fraction = Double(step) / Double(steps)
            let p = point(center: center, radius: radius(fraction), angle: angle(fraction), seed: seed)
            step == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        path.closeSubpath()
        return path
    }

    func path(center: CGPoint, radius r: Double, seed: UInt64) -> Path {
        var path = Path()
        let steps = 180
        for step in 0...steps {
            let a = 2 * Double.pi * Double(step) / Double(steps)
            let p = point(center: center, radius: r, angle: a, seed: seed)
            step == 0 ? path.move(to: p) : path.addLine(to: p)
        }
        path.closeSubpath()
        return path
    }
}

/// How a trunk's outline strays from a circle: a few gentle lobes added together. Every ring
/// shares it, so they stay concentric. Angles are in screen space, so 3π/2 is twelve o'clock.
struct TrunkShape: Equatable {
    struct Lobe: Equatable {
        /// How many bulges go round the trunk.
        var count: Int
        /// How far each bulge stands out, as a fraction of the radius.
        var amplitude: Double
        var phase: Double
    }

    var lobes: [Lobe]

    /// The tree of all practice: the familiar, slightly lopsided round.
    static let all = TrunkShape(lobes: [.init(count: 2, amplitude: 0.025, phase: 1.3),
                                        .init(count: 3, amplitude: 0.015, phase: 0.4),
                                        .init(count: 5, amplitude: 0.008, phase: 2.1)])

    /// Partway from one outline to another. The outline is a sum of lobes, so fading one set out
    /// while the other fades in passes smoothly through the shapes between.
    static func blend(_ from: TrunkShape, _ to: TrunkShape, by t: Double) -> TrunkShape {
        let t = min(max(t, 0), 1)
        if t == 0 { return from }
        if t == 1 { return to }
        func scaled(_ lobes: [Lobe], _ k: Double) -> [Lobe] {
            lobes.map { Lobe(count: $0.count, amplitude: $0.amplitude * k, phase: $0.phase) }
        }
        return TrunkShape(lobes: scaled(from.lobes, 1 - t) + scaled(to.lobes, t))
    }

    static func of(_ mode: SessionMode?) -> TrunkShape {
        switch mode {
        case nil: .all
        // A soft oval leaning a little, like a trunk grown in a steady wind.
        case .natural: TrunkShape(lobes: [.init(count: 2, amplitude: 0.045, phase: 0.9),
                                          .init(count: 3, amplitude: 0.008, phase: 1.9)])
        // An egg, fuller on one side: the long exhale.
        case .cyclicSigh: TrunkShape(lobes: [.init(count: 1, amplitude: 0.045, phase: 2.4),
                                             .init(count: 2, amplitude: 0.015, phase: 0.9),
                                             .init(count: 4, amplitude: 0.005, phase: 0.3)])
        // A rounded square, corners on the diagonals.
        case .box: TrunkShape(lobes: [.init(count: 4, amplitude: 0.03, phase: -.pi / 2),
                                      .init(count: 2, amplitude: 0.008, phase: 0.7)])
        // Taller than wide, from feet to crown.
        case .bodyScan: TrunkShape(lobes: [.init(count: 2, amplitude: 0.04, phase: -.pi / 2),
                                           .init(count: 5, amplitude: 0.006, phase: 1.1)])
        // Gently lobed, one lobe per widening circle.
        case .lovingKindness: TrunkShape(lobes: [.init(count: 5, amplitude: 0.018, phase: 0.6),
                                                 .init(count: 2, amplitude: 0.015, phase: 2.0),
                                                 .init(count: 3, amplitude: 0.008, phase: 0.2)])
        // Almost round, with many fine ripples: nothing to hold on to.
        case .openAwareness: TrunkShape(lobes: [.init(count: 2, amplitude: 0.012, phase: 0.5),
                                                .init(count: 7, amplitude: 0.009, phase: 1.4),
                                                .init(count: 11, amplitude: 0.005, phase: 2.6)])
        }
    }
}

enum Wood {
    static let latewood = Color(red: 0.62, green: 0.42, blue: 0.26)
    static let dormant = Color(red: 0.45, green: 0.29, blue: 0.17)
    static let bark = Color(red: 0.30, green: 0.20, blue: 0.13)
    static let pith = Color(red: 0.55, green: 0.38, blue: 0.24)
    static let mark = Color(red: 0.42, green: 0.26, blue: 0.15)
    /// The dark eye of a knot.
    static let knot = Color(red: 0.33, green: 0.20, blue: 0.11)
    /// A seasoning check, darker than the wood it splits.
    static let check = Color(red: 0.36, green: 0.23, blue: 0.13)
    /// The thin living layer under the bark.
    static let cambium = Color(red: 0.55, green: 0.40, blue: 0.27)
    /// A ring growing or just grown, and today's place round the bark: the gold of now, in its
    /// amber, since the mark's own gold is the very colour of pale ash and would vanish on it.
    static let glow = Palette.now
    /// A ring outside the highlighted group: still there, just quiet.
    static let faded = Color(red: 0.93, green: 0.90, blue: 0.86)

    /// The mode's wood, for a legend.
    static func swatch(for mode: SessionMode?) -> Color {
        let base = earlywood(for: mode)
        return Color(red: base.r, green: base.g, blue: base.b)
    }

    /// Each practice is its own wood, so the global tree shows which mode grew each ring.
    /// Heartwood is the same wood, darker, as in a real trunk (`heartwood` 0...1, partway while a
    /// ring merges). `warmth` is the season it grew in: summer's wood paler, winter's darker.
    static func band(mode: SessionMode?, heartwood: Double, warmth: Double = 0, seed: UInt64) -> Color {
        let c = shade(earlywood(for: mode), heartwood: heartwood, warmth: warmth, seed: seed)
        return Color(red: c.r, green: c.g, blue: c.b)
    }

    static func shade(_ base: (r: Double, g: Double, b: Double), heartwood: Double, warmth: Double,
                      seed: UInt64) -> (r: Double, g: Double, b: Double) {
        let shade = Double(seed % 97) / 97 * 0.06 - 0.03
        let depth = 1 - 0.18 * min(max(heartwood, 0), 1)
        var c = (r: base.r * depth + shade, g: base.g * depth + shade, b: base.b * depth + shade)
        let w = min(max(warmth, -1), 1)
        if w > 0 {
            // Towards the pale cream of fast spring growth.
            let k = 0.2 * w
            c = (c.r + (0.97 - c.r) * k, c.g + (0.91 - c.g) * k, c.b + (0.80 - c.b) * k)
        } else {
            // Denser, darker and a little redder, as the year closes.
            let k = -w
            c = (c.r * (1 - 0.08 * k), c.g * (1 - 0.11 * k), c.b * (1 - 0.14 * k))
        }
        return c
    }

    private static func earlywood(for mode: SessionMode?) -> (r: Double, g: Double, b: Double) {
        switch mode {
        case .natural, nil: (0.87, 0.74, 0.56)   // pale ash
        case .cyclicSigh: (0.80, 0.58, 0.44)     // cherry
        case .box: (0.80, 0.72, 0.46)            // oak
        case .bodyScan: (0.70, 0.56, 0.42)       // walnut
        case .lovingKindness: (0.86, 0.64, 0.58) // pear
        case .openAwareness: (0.80, 0.78, 0.68)  // birch
        }
    }
}

#Preview {
    let day = 86_400.0
    let start = Date.now.addingTimeInterval(-40 * day)
    let sources = (0..<30).compactMap { i -> RingSource? in
        guard i % 7 != 3 else { return nil }
        let minutes = Double([3, 5, 5, 10, 5][i % 5])
        let catches = (0..<(i % 6)).map { Double($0) / Double(max(1, i % 6)) + 0.07 }
        return RingSource(date: start.addingTimeInterval(Double(i) * day), minutes: minutes,
                          catchFractions: catches, mode: i % 3 == 0 ? .cyclicSigh : .natural)
    }
    return TreeRingView(rings: RingLayout.rings(for: sources)).padding()
}
