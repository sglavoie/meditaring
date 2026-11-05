import SwiftUI

/// A cross-section of the meditator's tree: pale sapwood with a ring per recent sit and its
/// returns as small dark marks, around darker heartwood where older months and years merge,
/// their returns shown as speckles. Thin dormant rings mark the breaks. Nothing is ever taken away.
struct TreeRingView: View {
    var rings: [TreeRing]
    /// When set, rings of every other group fade back so this group's stand out.
    var highlight: String? = nil
    /// The trunk's outline. Each practice grows its own shape, so its tree is recognisable.
    var shape: TrunkShape = .all

    private var wobble: Wobble { Wobble(shape: shape) }

    /// Roughly five daily five-minute sits.
    private static let youngTreeRadius = 30.0

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outermost = rings.last?.outer ?? RingLayout.pithRadius
            let bark = max(1.5, min(size.width, size.height) * 0.012)
            // A young tree is drawn at its true size so it visibly grows; it only fills the frame later.
            let displayed = max(outermost, Self.youngTreeRadius)
            let scale = (min(size.width, size.height) / 2 - bark) / (displayed * (1 + wobble.maxShape))

            // Outermost first: each ring fills its whole disc and the next ring in covers the middle.
            for ring in rings.reversed() {
                let disc = wobble.path(center: center, radius: ring.outer * scale, seed: ring.seed)
                guard ring.kind == .growth else {
                    context.fill(disc, with: .color(Wood.dormant))
                    // However small the tree draws a break, it stays visible.
                    if ring.width * scale < 1 {
                        context.stroke(disc, with: .color(Wood.dormant), lineWidth: 1)
                    }
                    continue
                }
                drawWood(of: ring, in: &context, center: center, scale: scale)
                let quiet = ring.segments.allSatisfy(isMuted)
                let edge = max(0.4, ring.width * scale * 0.12)
                context.stroke(disc, with: .color(Wood.latewood.opacity(quiet ? 0.25 : 1)), lineWidth: edge)
                if ring.span == .sit {
                    if !quiet { drawMarks(of: ring, in: &context, center: center, scale: scale) }
                } else {
                    drawSpeckles(of: ring, in: &context, center: center, scale: scale)
                }
            }

            let pith = wobble.path(center: center, radius: RingLayout.pithRadius * scale, seed: 0)
            context.fill(pith, with: .color(Wood.pith))
            if let last = rings.last {
                let rim = wobble.path(center: center, radius: last.outer * scale + bark / 2, seed: last.seed)
                context.stroke(rim, with: .color(Wood.bark), lineWidth: bark)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func isMuted(_ segment: TreeRing.Segment) -> Bool {
        highlight != nil && segment.group != highlight
    }

    /// A single practice fills the disc; mixed practice is one wedge per mode, clockwise from
    /// twelve o'clock, sized by its share of the minutes.
    private func drawWood(of ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        func color(_ segment: TreeRing.Segment) -> Color {
            isMuted(segment) ? Wood.faded : Wood.band(mode: segment.mode, heartwood: ring.isHeartwood, seed: ring.seed)
        }
        let radius = ring.outer * scale
        guard ring.segments.count > 1 else {
            let only = ring.segments.first ?? TreeRing.Segment(mode: nil, group: nil, fraction: 1)
            context.fill(wobble.path(center: center, radius: radius, seed: ring.seed), with: .color(color(only)))
            return
        }
        var start = 0.0
        for segment in ring.segments {
            let end = start + segment.fraction
            context.fill(wobble.wedge(center: center, radius: radius, from: start, to: end, seed: ring.seed),
                         with: .color(color(segment)))
            start = end
        }
    }

    private func drawMarks(of ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        guard !ring.marks.isEmpty else { return }
        let lineWidth = max(0.6, ring.width * scale * 0.18)
        for fraction in ring.marks {
            let angle = wobble.angle(fraction)
            let from = wobble.point(center: center, radius: (ring.inner + ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            let to = wobble.point(center: center, radius: (ring.outer - ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            var tick = Path()
            tick.move(to: from)
            tick.addLine(to: to)
            context.stroke(tick, with: .color(Wood.mark), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }
    }

    /// A merged ring has too many returns to mark one by one, so they show as speckles: one per
    /// return, up to what the ring's area can hold without turning solid.
    private func drawSpeckles(of ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        let inner = ring.inner * scale
        let outer = ring.outer * scale
        let area = Double.pi * (outer * outer - inner * inner)
        let count = min(ring.returns, Int(area / 40), 400)
        guard count > 0 else { return }
        let dot = min(1.6, max(0.8, (outer - inner) * 0.3))
        var rng = SplitMix64(seed: ring.seed)
        for _ in 0..<count {
            let fraction = rng.unit()
            let depth = 0.15 + 0.7 * rng.unit()
            if let segment = segment(of: ring, at: fraction), isMuted(segment) { continue }
            let p = wobble.point(center: center, radius: inner + (outer - inner) * depth,
                                 angle: wobble.angle(fraction), seed: ring.seed)
            context.fill(Path(ellipseIn: CGRect(x: p.x - dot / 2, y: p.y - dot / 2, width: dot, height: dot)),
                         with: .color(Wood.mark.opacity(0.8)))
        }
    }

    private func segment(of ring: TreeRing, at fraction: Double) -> TreeRing.Segment? {
        var start = 0.0
        for segment in ring.segments {
            start += segment.fraction
            if fraction < start { return segment }
        }
        return ring.segments.last
    }

    private var accessibilityText: String {
        let growth = rings.filter { $0.kind == .growth }
        if growth.isEmpty { return "A seedling. Your first ring will grow here." }
        let recent = growth.filter { $0.span == .sit }.count
        let months = growth.filter { $0.span == .month }.count
        let years = growth.filter { $0.span == .year }.count
        var parts = [Format.count(recent, "recent sit")]
        if months > 0 { parts.append(Format.count(months, "older month")) }
        if years > 0 { parts.append(Format.count(years, "earlier year")) }
        let lit = highlight.map { group in growth.filter { $0.segments.contains { $0.group == group } }.count }
        return "A tree of " + parts.joined(separator: ", ")
            + (lit.map { ". \(Format.count($0, "ring")) highlighted." } ?? ".")
    }
}

/// The tree's shared, slightly irregular outline, so rings stay roughly concentric like real wood.
private struct Wobble {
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
    /// A ring outside the highlighted group: still there, just quiet.
    static let faded = Color(red: 0.93, green: 0.90, blue: 0.86)

    /// The mode's wood, for a legend.
    static func swatch(for mode: SessionMode?) -> Color {
        let base = earlywood(for: mode)
        return Color(red: base.r, green: base.g, blue: base.b)
    }

    /// Each practice is its own wood, so the global tree shows which mode grew each ring.
    /// Heartwood is the same wood, darker, as in a real trunk.
    static func band(mode: SessionMode?, heartwood: Bool, seed: UInt64) -> Color {
        let base = earlywood(for: mode)
        let shade = Double(seed % 97) / 97 * 0.06 - 0.03
        let depth = heartwood ? 0.82 : 1
        return Color(red: base.r * depth + shade, green: base.g * depth + shade, blue: base.b * depth + shade)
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
