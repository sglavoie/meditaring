import SwiftUI

extension TreeRingView {
    func drawGrowing(_ ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double, edge: Double) {
        guard growth > 0 else { return }
        let radius = ring.outer * scale
        let segment = ring.segments.first ?? TreeRing.Segment(mode: nil, group: nil, fraction: 1)
        context.fill(wobble.wedge(center: center, radius: radius, from: 0, to: growth, seed: ring.seed),
                     with: .color(Wood.band(mode: oneWood ? nil : segment.mode, heartwood: 0, warmth: ring.warmth,
                                            seed: ring.seed)))
        context.stroke(wobble.arc(center: center, radius: radius, from: 0, to: growth, seed: ring.seed),
                       with: .color(Wood.latewood), style: StrokeStyle(lineWidth: edge, lineCap: .round))
    }

    /// The growing ring drawn over in gold, with a bright front, so it reads at any size of tree.
    /// Drawn after every ring, since the rings inside it would cover a line this wide.
    func drawGrowingGold(_ ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        guard growth > 0 else { return }
        let mid = (ring.inner + ring.outer) / 2 * scale
        let width = Self.glowWidth(ring, scale: scale)
        context.stroke(wobble.arc(center: center, radius: mid, from: 0, to: growth, seed: ring.seed),
                       with: .color(Wood.glow.opacity(0.9)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        // Each return reached so far, as a dark tick across the gold.
        for fraction in ring.marks where fraction <= growth {
            let angle = wobble.angle(fraction)
            var tick = Path()
            tick.move(to: wobble.point(center: center, radius: mid - width * 0.6, angle: angle, seed: ring.seed))
            tick.addLine(to: wobble.point(center: center, radius: mid + width * 0.6, angle: angle, seed: ring.seed))
            context.stroke(tick, with: .color(Wood.mark), style: StrokeStyle(lineWidth: max(1.2, width * 0.3), lineCap: .round))
        }
        let front = wobble.point(center: center, radius: mid, angle: wobble.angle(growth), seed: ring.seed)
        let dot = width * 0.9 + 1.5
        context.fill(Path(ellipseIn: CGRect(x: front.x - dot, y: front.y - dot, width: 2 * dot, height: 2 * dot)),
                     with: .color(Wood.glow))
    }

    /// Today's ring, waiting: a faint dashed gold line round the bark, where the bark will be once
    /// today's sit has grown its ring. Not a nag: a place set at the table.
    func drawWaiting(after last: TreeRing, opacity: Double, in context: inout GraphicsContext, center: CGPoint,
                             scale: Double, bark: Double) {
        let now = last.outer * scale + bark * (lifelike ? 1.5 : 1)
        let radius = max((last.outer + waiting) * scale + bark * 0.5, now + bark * 1.4)
        // Fades in with the reserve as it opens, so a new day's line arrives rather than appears.
        let opening = min(1, waiting / 1.5)
        let line = wobble.path(center: center, radius: radius, seed: last.seed)
        context.stroke(line, with: .color(Wood.glow.opacity(0.55 * opening * opacity)),
                       style: StrokeStyle(lineWidth: max(0.8, bark * 0.28), lineCap: .round, dash: [0.1, max(3, bark * 1.1)]))
    }

    /// The waiting line on a layer of its own, brightening on each in-breath and dimming on each
    /// out-breath, so only its opacity moves and the wood beneath is never redrawn for it.
    func waitingLine(breath: [TreeBreath.Step]) -> some View {
        let rings = Self.emphasize(self.rings, by: emphasis)
        return Canvas { context, size in
            guard waiting > 0.01, growingIndex == nil, RingClock.progress(replayClock) >= 1, let last = rings.last else { return }
            viewport.apply(to: &context, in: size)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let scale = Self.scale(size: size, rings: rings, shape: shape, reserve: waiting)
            // Brighter than the still line, since it spends half its time dim.
            drawWaiting(after: last, opacity: 1.5, in: &context, center: center, scale: scale, bark: Self.bark(size))
        }
        .modifier(WaitingGlint(breath: breath))
        .allowsHitTesting(false)
    }


    /// At least a few points wide, however thin the ring is on this tree.
    static func glowWidth(_ ring: TreeRing, scale: Double) -> Double {
        // Never so wide that the wood of a widened ring can't be seen round it.
        min(11, max(4, ring.width * scale * 0.8))
    }

    /// The bark round the outside. While the newest ring grows, it steps out to the new ring
    /// behind the growing front; while replaying, it follows the growth out from the pith.
    func drawBark(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double, bark: Double,
                          revealed: Double, whole: Bool) {
        guard let last = rings.last else { return }
        let inside: (Double) -> Double
        let seed: UInt64
        if let growingIndex {
            let previous = growingIndex > 0 ? rings[growingIndex - 1].outer : RingLayout.pithRadius
            let front = growth
            inside = { fraction in
                // A short, smooth step at the front rather than a hard notch.
                let t = min(max((front - fraction) / 0.02, 0), 1)
                let reached = t * t * (3 - 2 * t)
                return (previous + (last.outer - previous) * reached) * scale
            }
            seed = last.seed
        } else {
            let edgeRing = whole ? last : rings.last { $0.inner < revealed } ?? last
            let radius = (whole ? last.outer : revealed) * scale
            inside = { _ in radius }
            seed = edgeRing.seed
        }
        guard lifelike else {
            context.stroke(wobble.path(center: center, seed: seed) { inside($0) + bark / 2 }, with: .color(Wood.bark), lineWidth: bark)
            return
        }
        // Real bark is thicker and never even: furrowed in a long slow rhythm, rough up close.
        let thick = bark * 1.5
        var shape = wobble.path(center: center, seed: seed, steps: 360) { fraction in
            inside(fraction) + thick * (1 + Self.barkFurrow(fraction, seed: seed))
        }
        shape.addPath(wobble.path(center: center, seed: seed, steps: 360) { inside($0) - 0.3 })
        context.fill(shape, with: .color(Wood.bark), style: FillStyle(eoFill: true))
        // The thin living layer just inside the bark, a shade lighter.
        context.stroke(wobble.path(center: center, seed: seed, steps: 360) { inside($0) + 0.5 },
                       with: .color(Wood.cambium), lineWidth: 0.8)
    }

    /// How far the bark stands out of its usual thickness at a point round the trunk, about -0.45...0.45.
    nonisolated private static func barkFurrow(_ fraction: Double, seed: UInt64) -> Double {
        let phase = Double(seed % 997) / 997 * 2 * .pi
        let slow = 0.22 * sin(2 * .pi * 9 * fraction + phase) + 0.12 * sin(2 * .pi * 23 * fraction + 2 * phase)
        var rng = SplitMix64(seed: UInt64(fraction * 360 + 0.5) &+ seed)
        return slow + 0.12 * (rng.unit() - 0.5) * 2
    }

    /// Seasoning checks: a few fine, crooked cracks in the heartwood of an old tree, as a log
    /// gets when it dries, each starting a little way out from the pith and opening, then closing
    /// again. Only a tree with half a year of heartwood shows them.
    func drawChecks(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        let heartwood = rings.filter { $0.isHeartwood && $0.kind == .growth }
        guard heartwood.count >= 6 || heartwood.contains(where: { $0.span == .year }),
              let edge = rings.last(where: \.isHeartwood)?.outer, let first = rings.first else { return }
        let pith = RingLayout.pithRadius
        let depth = edge - pith
        guard depth * scale > 24 else { return }
        var rng = SplitMix64(seed: first.seed ^ 0xC3A5_C85C_97CB_3127)
        let count = 3 + Int(rng.unit() * 3)
        for index in 0..<count {
            // Spread round the trunk, never two close together.
            let fraction = (Double(index) + 0.2 + 0.6 * rng.unit()) / Double(count)
            let from = pith + depth * (0.12 + 0.3 * rng.unit())
            let to = min(edge, from + depth * (0.2 + 0.3 * rng.unit()))
            let widest = min(1.4, max(0.6, depth * scale * 0.01))
            let steps = 18
            var left: [CGPoint] = [], right: [CGPoint] = []
            var drift = 0.0
            for step in 0...steps {
                let t = Double(step) / Double(steps)
                drift += (rng.unit() - 0.5) * 0.05
                let radius = (from + (to - from) * t) * scale
                // Crooked along the grain, a degree or two at a time.
                let angle = wobble.angle(fraction) + drift * 0.35
                let half = widest * pow(sin(.pi * t), 0.8) + 0.1
                let normal = angle + .pi / 2
                let p = wobble.point(center: center, radius: radius, angle: angle, seed: 0)
                left.append(CGPoint(x: p.x + half * cos(normal), y: p.y + half * sin(normal)))
                right.append(CGPoint(x: p.x - half * cos(normal), y: p.y - half * sin(normal)))
            }
            var crack = Path()
            crack.addLines(left + right.reversed())
            crack.closeSubpath()
            context.fill(crack, with: .color(Wood.check.opacity(0.6)))
        }
    }

    /// A knot: a small dark eye in the wood with the grain bent round it, where a milestone was reached.
    func drawKnot(_ knot: TreeRing.Knot, of ring: TreeRing, opacity: Double, in context: inout GraphicsContext,
                          center: CGPoint, scale: Double) {
        let angle = wobble.angle(knot.fraction)
        let mid = (ring.inner + ring.outer) / 2 * scale
        let p = wobble.point(center: center, radius: mid, angle: angle, seed: ring.seed)
        let length = min(10, max(4.5, ring.width * scale * 1.1))
        var knotContext = context
        knotContext.opacity = opacity
        knotContext.translateBy(x: p.x, y: p.y)
        // Long along the ring, as a knot is drawn out along the grain.
        knotContext.rotate(by: .radians(angle + .pi / 2))
        func oval(_ w: Double, _ h: Double) -> Path {
            Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        }
        knotContext.fill(oval(length * 1.9, length * 1.15), with: .color(Wood.latewood.opacity(0.35)))
        knotContext.stroke(oval(length * 1.45, length * 0.9), with: .color(Wood.latewood.opacity(0.8)), lineWidth: 0.6)
        knotContext.fill(oval(length, length * 0.62), with: .color(Wood.knot))
        knotContext.fill(oval(length * 0.4, length * 0.24).offsetBy(dx: -length * 0.12, dy: -length * 0.08),
                         with: .color(Wood.latewood.opacity(0.7)))
    }

    func drawSelection(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        guard let selected, rings.indices.contains(selected.lowerBound), rings.indices.contains(selected.upperBound)
        else { return }
        let first = rings[selected.lowerBound], last = rings[selected.upperBound]
        // As fine up close as from afar, so a zoomed-in ring isn't buried under its outline.
        let line = max(1.5, min(2.5, (last.outer - first.inner) * scale * viewport.zoom * 0.3)) / viewport.zoom
        // In ink with a light edge inside it, like a pencil line on a specimen: dark enough for
        // pale sapwood, edged so it still shows on the heartwood, and never the gold of a ring growing.
        for (radius, seed) in [(first.inner, first.seed), (last.outer, last.seed)] where radius > RingLayout.pithRadius {
            let path = wobble.path(center: center, radius: radius * scale, seed: seed)
            context.stroke(path, with: .color(Palette.pickInk.opacity(0.9)), lineWidth: line * 1.3)
            context.stroke(path, with: .color(Palette.pickPaper.opacity(0.85)), lineWidth: line * 0.45)
        }
    }

    /// How far a segment has faded back, 0...1, partway through a change of highlight.
    func muted(_ segment: TreeRing.Segment) -> Double {
        func amount(_ highlight: String?) -> Double { highlight != nil && segment.group != highlight ? 1 : 0 }
        let p = RingClock.progress(highlightClock)
        return amount(fadingHighlight) * (1 - p) + amount(highlight) * p
    }

    /// How far a segment shows its own practice's wood on a tree of one wood, 0...1, partway
    /// through a change of highlight: only a highlighted group's rings do.
    func lit(_ segment: TreeRing.Segment) -> Double {
        guard oneWood else { return 1 }
        func amount(_ highlight: String?) -> Double { highlight != nil && segment.group == highlight ? 1 : 0 }
        let p = RingClock.progress(highlightClock)
        return amount(fadingHighlight) * (1 - p) + amount(highlight) * p
    }

    /// A single practice fills the disc; mixed practice is one wedge per mode, clockwise from
    /// twelve o'clock, sized by its share of the minutes. On a tree of one wood, a mixed ring is one
    /// wood too until one of its practices is highlighted.
    func drawWood(of ring: TreeRing, outer: Double, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        let heartwood = ring.isHeartwood ? 1 : ring.merging
        func color(_ segment: TreeRing.Segment) -> Color {
            let own = Wood.band(mode: segment.mode, heartwood: heartwood, warmth: ring.warmth, seed: ring.seed)
            let shown = lit(segment)
            let wood = shown >= 1 ? own
                : Wood.band(mode: nil, heartwood: heartwood, warmth: ring.warmth, seed: ring.seed).mix(with: own, by: shown)
            let amount = muted(segment)
            return amount <= 0 ? wood : wood.mix(with: Wood.faded, by: amount)
        }
        let radius = outer * scale
        let asOne = oneWood && ring.segments.allSatisfy { lit($0) <= 0 }
        guard ring.segments.count > 1, !asOne else {
            let only = ring.segments.first ?? TreeRing.Segment(mode: nil, group: nil, fraction: 1)
            context.fill(wobble.path(center: center, radius: radius, seed: ring.seed), with: .color(color(only)))
            drawGrain(of: ring, outer: outer, quiet: muted(only), in: &context, center: center, scale: scale)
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

    /// The darker, denser wood each ring lays down last, deepening towards its outer edge, so a
    /// ring reads as a season's growth rather than a drawn line.
    func drawLatewood(of ring: TreeRing, outer: Double, quiet: Double, in context: inout GraphicsContext,
                              center: CGPoint, scale: Double) {
        let width = (outer - ring.inner) * scale
        guard quiet < 1, width >= 2.5 else { return }
        let strength = 1 - 0.8 * quiet
        // Two soft bands, the wider one fainter, so the colour deepens rather than steps.
        for (share, opacity) in [(0.55, 0.10), (0.25, 0.14)] {
            let band = width * share
            context.stroke(wobble.path(center: center, radius: outer * scale - band / 2, seed: ring.seed),
                           with: .color(Wood.latewood.opacity(opacity * strength)), lineWidth: band)
        }
    }

    /// Within a wide ring, a hairline or two of finer growth, as real wood has.
    func drawGrain(of ring: TreeRing, outer: Double, quiet: Double, in context: inout GraphicsContext,
                           center: CGPoint, scale: Double) {
        guard lifelike, quiet < 1, outer >= ring.outer, ring.width * scale >= 3.5 else { return }
        var rng = SplitMix64(seed: ring.seed ^ 0x5851_F42D_4C95_7F2D)
        let lines = ring.width * scale >= 9 ? 2 : 1
        for line in 0..<lines {
            let depth = (Double(line) + 0.35 + 0.3 * rng.unit()) / Double(lines)
            let radius = (ring.inner + ring.width * depth) * scale
            context.stroke(wobble.path(center: center, radius: radius, seed: ring.seed &+ UInt64(line + 1)),
                           with: .color(Wood.latewood.opacity(0.2 * (1 - quiet))), lineWidth: 0.5)
        }
    }

    func drawMarks(_ marks: [Double], of ring: TreeRing, opacity: Double, in context: inout GraphicsContext,
                           center: CGPoint, scale: Double) {
        guard !marks.isEmpty else { return }
        let lineWidth = max(0.6, ring.width * scale * 0.18)
        for fraction in marks {
            let angle = wobble.angle(fraction)
            let from = wobble.point(center: center, radius: (ring.inner + ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            let to = wobble.point(center: center, radius: (ring.outer - ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            var tick = Path()
            tick.move(to: from)
            tick.addLine(to: to)
            context.stroke(tick, with: .color(Wood.mark.opacity(opacity)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }
    }

    /// A merged ring has too many returns to mark one by one, so they show as speckles: one per
    /// return, up to what the ring's area can hold without turning solid.
    func drawSpeckles(of ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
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
            let shown = segment(of: ring, at: fraction).map { 1 - muted($0) } ?? 1
            guard shown > 0 else { continue }
            let p = wobble.point(center: center, radius: inner + (outer - inner) * depth,
                                 angle: wobble.angle(fraction), seed: ring.seed)
            context.fill(Path(ellipseIn: CGRect(x: p.x - dot / 2, y: p.y - dot / 2, width: dot, height: dot)),
                         with: .color(Wood.mark.opacity(0.8 * shown)))
        }
    }

    func segment(of ring: TreeRing, at fraction: Double) -> TreeRing.Segment? {
        var start = 0.0
        for segment in ring.segments {
            start += segment.fraction
            if fraction < start { return segment }
        }
        return ring.segments.last
    }
}
