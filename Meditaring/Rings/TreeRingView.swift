import SwiftUI

/// A cross-section of the meditator's tree: pale sapwood with a ring per recent sit and its
/// returns as small dark marks, around darker heartwood where older months and years merge,
/// their returns shown as speckles. Thin dormant rings mark the breaks. Nothing is ever taken away.
struct TreeRingView: View, @MainActor Animatable {
    var rings: [TreeRing]
    /// When set, rings of every other group fade back so this group's stand out.
    var highlight: String? = nil
    /// The highlight fading out while `highlight` fades in.
    var fadingHighlight: String? = nil
    /// Counts up by one for each change of highlight; the fraction past the last whole number is
    /// how far the fade has gone. See `RingClock`.
    var highlightClock: Double = 0
    /// Counts up by one for each replay of the tree's growth, as `highlightClock` does for fades.
    var replayClock: Double = 0
    /// How far round the newest ring has grown, 0...1, as it's drawn after a sit.
    var growth: Double = 1
    /// How brightly the newest ring still shows in gold after growing, 0...1. While it grows it's
    /// drawn in gold, so a three-minute ring stands out even on a tree of years; then it settles.
    var newRingGlow: Double = 0
    /// The rings tapped to see what they hold, outlined together in ink: one ring, or a day of sits.
    var selected: ClosedRange<Int>? = nil
    /// How far the tree is zoomed in and moved, while it's explored up close.
    var viewport = TreeViewport()
    /// The trunk's outline. Each practice grows its own shape, so its tree is recognisable.
    var shape: TrunkShape = .all
    /// How far the newest ring is drawn wider than it is, 0...1, so a few minutes' ring can be
    /// seen growing on a tree of years. The rings inside make room for it, and nothing is cut off.
    var emphasis: Double = 0
    /// Drawn as a slice of real wood: fine grain, seasoning checks in old heartwood, rough bark
    /// and a soft shadow beneath. Off for the widget's small picture.
    var lifelike = false
    /// Whether a lifelike slice casts its own shadow. Off where the slice turns, so the shadow can be
    /// cast from outside the turn and stay put beneath it.
    var castsShadow = true
    /// A ring's carved word, cut into the wood along the middle of the ring and reading clockwise
    /// over the top of the slice, so it's upright. Each ring's sits a little to one side or the
    /// other, so a stack of carved rings doesn't line up like a ruler. Too small to read, it's left out.
    private func drawEngraving(_ ring: TreeRing, opacity: Double, in context: inout GraphicsContext,
                               center: CGPoint, scale: Double) {
        let size = min(ring.width * scale * 0.62, 15)
        guard size * viewport.zoom >= 2, opacity > 0.05 else { return }
        let mid = (ring.inner + ring.outer) / 2 * scale
        guard mid > size else { return }
        let font = Font.serif(fixedSize: size).italic()
        let glyphs = ring.note.map { character in
            (dark: context.resolve(Text(String(character)).font(font).foregroundStyle(Wood.mark.opacity(0.62 * opacity))),
             light: context.resolve(Text(String(character)).font(font).foregroundStyle(Color.white.opacity(0.22 * opacity))))
        }
        // A little open, as letters cut by hand are.
        let widths = glyphs.map { $0.dark.measure(in: CGSize(width: 1000, height: 1000)).width + size * 0.06 }
        let total = widths.reduce(0, +)
        // Never more than most of the way round.
        guard total / mid < 1.7 * .pi else { return }
        var rng = SplitMix64(seed: ring.seed ^ 0xC2B2_AE3D_27D4_EB4F)
        let middle = (rng.unit() - 0.5) * 0.16
        var angle = wobble.angle(middle) - total / mid / 2
        for (glyph, width) in zip(glyphs, widths) {
            let at = angle + width / mid / 2
            let point = wobble.point(center: center, radius: mid, angle: at, seed: ring.seed)
            var letter = context
            letter.translateBy(x: point.x, y: point.y)
            letter.rotate(by: .radians(at + .pi / 2))
            // Incised: a faint light edge just below each stroke, the cut itself dark.
            letter.draw(glyph.light, at: CGPoint(x: 0, y: size * 0.05), anchor: .center)
            letter.draw(glyph.dark, at: .zero, anchor: .center)
            angle += width / mid
        }
    }

    /// Today's ring, waiting: on a day not yet sat, how wide the ring the chosen length would grow
    /// is, in the rings' own units. A faint gold line is drawn where its outer edge will be, and
    /// the tree is scaled as it will be once it has grown, so the summary's ring lands on the line.
    /// 0 draws none.
    var waiting: Double = 0
    /// Whether the words carved into sit rings are cut into the wood along them, as in Explore and
    /// on a print. At home a ring's word shows in its label instead.
    var engraves = false
    /// Grown as one wood, as a real trunk is: the tree of all practice. A practice's own wood comes
    /// through only where its group is highlighted, so its rings can still be told apart on asking.
    var oneWood = false
    /// The breath today's waiting ring brightens and dims with, so the place set for it glints
    /// rather than sitting there; nil leaves it still (and with Reduce Motion it stays still).
    var waitingBreath: [TreeBreath.Step]? = nil
    /// Whether the view keeps itself square. Off, it fills whatever frame it's given, the slice
    /// fitted to the shorter side and centred, so zoomed in it can run edge to edge of a tall screen.
    var square = true

    var animatableData: AnimatablePair<AnimatablePair<AnimatablePair<AnimatablePair<Double, Double>, AnimatablePair<AnimatablePair<Double, Double>, Double>>,
                                                      TreeViewport.AnimatableData>, Double> {
        get {
            AnimatablePair(AnimatablePair(AnimatablePair(AnimatablePair(highlightClock, replayClock),
                                                         AnimatablePair(AnimatablePair(growth, newRingGlow), emphasis)),
                                          viewport.animatableData),
                           waiting)
        }
        set {
            highlightClock = newValue.first.first.first.first
            replayClock = newValue.first.first.first.second
            growth = newValue.first.first.second.first.first
            newRingGlow = newValue.first.first.second.first.second
            emphasis = newValue.first.first.second.second
            viewport.animatableData = newValue.first.second
            waiting = newValue.second
        }
    }

    /// The share of the radius the newest ring takes when fully emphasized, at the least.
    nonisolated static let emphasizedShare = 0.2

    /// The rings with the newest one widened by `amount` (0...1) to at least `emphasizedShare` of
    /// the radius, the rings inside squeezed to make room. The outermost edge doesn't move.
    nonisolated static func emphasize(_ rings: [TreeRing], by amount: Double) -> [TreeRing] {
        guard amount > 0, rings.count > 1, let last = rings.last, last.kind == .growth else { return rings }
        let pith = RingLayout.pithRadius
        let wanted = max(last.width, emphasizedShare * (last.outer - pith))
        guard wanted > last.width + 1e-9, last.inner > pith else { return rings }
        let newInner = last.outer - wanted
        let squeeze = (newInner - pith) / (last.inner - pith)
        let stretch = wanted / last.width
        func moved(_ r: Double) -> Double {
            let target = r <= last.inner ? pith + (r - pith) * squeeze : newInner + (r - last.inner) * stretch
            return r + (target - r) * min(amount, 1)
        }
        return rings.map { ring in
            var ring = ring
            ring.inner = moved(ring.inner)
            ring.outer = moved(ring.outer)
            return ring
        }
    }

    /// The tree's outer edge, bark included, as drawn in `size`: for the light that plays over it.
    nonisolated static func outline(in size: CGSize, rings: [TreeRing], shape: TrunkShape, reserve: Double = 0) -> Path {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outermost = rings.last?.outer ?? RingLayout.pithRadius
        let radius = outermost * scale(size: size, rings: rings, shape: shape, reserve: reserve) + bark(size)
        return Wobble(shape: shape).path(center: center, radius: radius, seed: rings.last?.seed ?? 0)
    }

    /// Where on screen a point of the ring at `index` falls, `fraction` of the way round.
    nonisolated static func point(onRing index: Int, fraction: Double, in size: CGSize, rings: [TreeRing],
                                  shape: TrunkShape, viewport: TreeViewport = TreeViewport(), reserve: Double = 0) -> CGPoint? {
        point(onPick: index...index, fraction: fraction, in: size, rings: rings, shape: shape, viewport: viewport, reserve: reserve)
    }

    /// Where on screen the middle of a run of rings falls, `fraction` of the way round.
    nonisolated static func point(onPick pick: ClosedRange<Int>, fraction: Double, in size: CGSize, rings: [TreeRing],
                                  shape: TrunkShape, viewport: TreeViewport = TreeViewport(), reserve: Double = 0) -> CGPoint? {
        guard rings.indices.contains(pick.lowerBound), rings.indices.contains(pick.upperBound) else { return nil }
        let wobble = Wobble(shape: shape)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let mid = (rings[pick.lowerBound].inner + rings[pick.upperBound].outer) / 2
            * scale(size: size, rings: rings, shape: shape, reserve: reserve)
        let p = wobble.point(center: center, radius: mid, angle: wobble.angle(fraction), seed: rings[pick.upperBound].seed)
        return viewport.toScreen(p, in: size)
    }

    /// How far round the tree a point on screen is, 0...1 clockwise from twelve o'clock.
    nonisolated static func fraction(at point: CGPoint, in size: CGSize, viewport: TreeViewport = TreeViewport()) -> Double {
        let p = viewport.toTree(point, in: size)
        let turn = (atan2(p.y - size.height / 2, p.x - size.width / 2) + .pi / 2) / (2 * .pi)
        return turn - turn.rounded(.down)
    }

    private var wobble: Wobble { Wobble(shape: shape) }

    /// Roughly five daily five-minute sits.
    nonisolated private static let youngTreeRadius = 30.0

    /// Points per unit of ring width, so the tree fits its frame with its bark. `reserve` leaves room
    /// outside the outermost ring for one still to grow, so the tree is drawn as it will be.
    nonisolated static func scale(size: CGSize, rings: [TreeRing], shape: TrunkShape, reserve: Double = 0) -> Double {
        let outermost = (rings.last?.outer ?? RingLayout.pithRadius) + max(0, reserve)
        // A young tree is drawn at its true size so it visibly grows; it only fills the frame later.
        let displayed = max(outermost, youngTreeRadius)
        // Room for the thickest a lifelike bark gets, so it's never cut off at the frame.
        return (min(size.width, size.height) / 2 - bark(size) * 2.2) / (displayed * (1 + Wobble(shape: shape).maxShape))
    }

    nonisolated private static func bark(_ size: CGSize) -> Double { max(1.5, min(size.width, size.height) * 0.012) }

    /// The ring under a point of a tree drawn in `size`, if any: nil on the pith or outside the bark.
    /// A tap that just misses, within `tolerance` points on screen, takes the nearest ring.
    nonisolated static func ring(at point: CGPoint, in size: CGSize, rings: [TreeRing], shape: TrunkShape,
                                 viewport: TreeViewport = TreeViewport(), tolerance: Double = 0, reserve: Double = 0) -> Int? {
        let p = viewport.toTree(point, in: size)
        let dx = p.x - size.width / 2, dy = p.y - size.height / 2
        let wobble = Wobble(shape: shape)
        let outline = wobble.radius(1, angle: atan2(dy, dx), seed: 0)
        let scale = scale(size: size, rings: rings, shape: shape, reserve: reserve)
        let r = (dx * dx + dy * dy).squareRoot() / scale / outline
        return RingSelection.ring(atRadius: r, in: rings, tolerance: tolerance / (scale * viewport.zoom))
    }

    /// The newest ring, while it's still growing round.
    private var growingIndex: Int? {
        guard growth < 1, let last = rings.indices.last, rings[last].kind == .growth else { return nil }
        return last
    }

    /// The marks the growing ring has passed, so each can be felt as the ring reaches it.
    private var marksPassed: Int {
        guard let growingIndex else { return 0 }
        return rings[growingIndex].marks.filter { $0 <= growth }.count
    }

    var body: some View {
        Canvas { context, size in
            let rings = Self.emphasize(self.rings, by: emphasis)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            viewport.apply(to: &context, in: size)
            let outermost = rings.last?.outer ?? RingLayout.pithRadius
            let bark = Self.bark(size)
            let scale = Self.scale(size: size, rings: rings, shape: shape, reserve: waiting)
            // Replaying, the tree grows out from the pith; otherwise all of it shows.
            let reveal = RingClock.progress(replayClock)
            let revealed = RingLayout.pithRadius + (outermost - RingLayout.pithRadius) * reveal

            // Outermost first: each ring fills its whole disc and the next ring in covers the middle.
            for (index, ring) in rings.enumerated().reversed() where ring.inner < revealed {
                let outer = min(ring.outer, revealed)
                let whole = ring.outer <= revealed
                let disc = wobble.path(center: center, radius: outer * scale, seed: ring.seed)
                guard ring.kind == .growth else {
                    context.fill(disc, with: .color(Wood.dormant))
                    // However small the tree draws a break, it stays visible.
                    if ring.width * scale < 1 {
                        context.stroke(disc, with: .color(Wood.dormant), lineWidth: 1)
                    }
                    continue
                }
                let edge = max(0.4, ring.width * scale * 0.12)
                if index == growingIndex {
                    drawGrowing(ring, in: &context, center: center, scale: scale, edge: edge)
                    continue
                }
                drawWood(of: ring, outer: outer, in: &context, center: center, scale: scale)
                let quiet = ring.segments.map(muted).min() ?? 0
                if lifelike { drawLatewood(of: ring, outer: outer, quiet: quiet, in: &context, center: center, scale: scale) }
                context.stroke(disc, with: .color(Wood.latewood.opacity(1 - 0.75 * quiet)), lineWidth: edge)
                guard whole else { continue }
                if ring.span == .sit {
                    let shown = (1 - quiet) * (1 - ring.merging)
                    if shown > 0 { drawMarks(ring.marks, of: ring, opacity: shown, in: &context, center: center, scale: scale) }
                } else {
                    drawSpeckles(of: ring, in: &context, center: center, scale: scale)
                }
            }

            if lifelike && reveal >= 1 {
                drawChecks(rings, in: &context, center: center, scale: scale)
            }
            if engraves && reveal >= 1 {
                for (index, ring) in rings.enumerated() where ring.kind == .growth && ring.span == .sit
                    && !ring.note.isEmpty && index != growingIndex {
                    let quiet = ring.segments.map(muted).min() ?? 0
                    drawEngraving(ring, opacity: 1 - 0.75 * quiet, in: &context, center: center, scale: scale)
                }
            }
            // Knots last among the wood, so a ring further out never covers one that spills over.
            for (index, ring) in rings.enumerated() where ring.kind == .growth && !ring.knots.isEmpty && ring.outer <= revealed {
                let reached = index == growingIndex ? growth : 1
                let quiet = ring.segments.map(muted).min() ?? 0
                for knot in ring.knots where knot.fraction <= reached {
                    drawKnot(knot, of: ring, opacity: 1 - 0.7 * quiet, in: &context, center: center, scale: scale)
                }
            }

            if let growingIndex {
                drawGrowingGold(rings[growingIndex], in: &context, center: center, scale: scale)
            } else if newRingGlow > 0, let last = rings.last, last.kind == .growth {
                let mid = (last.inner + last.outer) / 2 * scale
                context.stroke(wobble.path(center: center, radius: mid, seed: last.seed),
                               with: .color(Wood.glow.opacity(0.9 * newRingGlow)),
                               lineWidth: Self.glowWidth(last, scale: scale))
            }

            let pith = wobble.path(center: center, radius: RingLayout.pithRadius * scale, seed: 0)
            context.fill(pith, with: .color(Wood.pith))
            drawBark(rings, in: &context, center: center, scale: scale, bark: bark, revealed: revealed, whole: reveal >= 1)
            if waitingBreath == nil, waiting > 0.01, reveal >= 1, growingIndex == nil, let last = rings.last {
                drawWaiting(after: last, opacity: 1, in: &context, center: center, scale: scale, bark: bark)
            }
            drawSelection(rings, in: &context, center: center, scale: scale)
        }
        .modifier(Squared(active: square))
        .modifier(grain)
        .overlay { if let waitingBreath { waitingLine(breath: waitingBreath) } }
        .shadow(color: lifelike && castsShadow ? Wood.bark.opacity(0.28) : .clear, radius: 14, x: 0, y: 9)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.55), trigger: marksPassed)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    /// The texture of sanded end grain over a lifelike slice (`WoodGrain.metal`), fixed to the
    /// wood as it's zoomed and moved.
    private var grain: WoodGrain {
        let rings = Self.emphasize(self.rings, by: emphasis)
        return WoodGrain(active: lifelike, outermost: rings.last?.outer ?? RingLayout.pithRadius, rings: rings,
                         shape: shape, reserve: waiting, viewport: viewport,
                         seed: Double((self.rings.first?.seed ?? 0) % 997) / 9.97)
    }

    /// The newest ring, drawn clockwise from twelve o'clock as far as it has grown, its returns
    /// appearing as the ring reaches them.
    private func drawGrowing(_ ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double, edge: Double) {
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
    private func drawGrowingGold(_ ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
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
    private func drawWaiting(after last: TreeRing, opacity: Double, in context: inout GraphicsContext, center: CGPoint,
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
    private func waitingLine(breath: [TreeBreath.Step]) -> some View {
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
    private static func glowWidth(_ ring: TreeRing, scale: Double) -> Double {
        // Never so wide that the wood of a widened ring can't be seen round it.
        min(11, max(4, ring.width * scale * 0.8))
    }

    /// The bark round the outside. While the newest ring grows, it steps out to the new ring
    /// behind the growing front; while replaying, it follows the growth out from the pith.
    private func drawBark(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double, bark: Double,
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
    private func drawChecks(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double) {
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
    private func drawKnot(_ knot: TreeRing.Knot, of ring: TreeRing, opacity: Double, in context: inout GraphicsContext,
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

    private func drawSelection(_ rings: [TreeRing], in context: inout GraphicsContext, center: CGPoint, scale: Double) {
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
    private func muted(_ segment: TreeRing.Segment) -> Double {
        func amount(_ highlight: String?) -> Double { highlight != nil && segment.group != highlight ? 1 : 0 }
        let p = RingClock.progress(highlightClock)
        return amount(fadingHighlight) * (1 - p) + amount(highlight) * p
    }

    /// How far a segment shows its own practice's wood on a tree of one wood, 0...1, partway
    /// through a change of highlight: only a highlighted group's rings do.
    private func lit(_ segment: TreeRing.Segment) -> Double {
        guard oneWood else { return 1 }
        func amount(_ highlight: String?) -> Double { highlight != nil && segment.group == highlight ? 1 : 0 }
        let p = RingClock.progress(highlightClock)
        return amount(fadingHighlight) * (1 - p) + amount(highlight) * p
    }

    /// A single practice fills the disc; mixed practice is one wedge per mode, clockwise from
    /// twelve o'clock, sized by its share of the minutes. On a tree of one wood, a mixed ring is one
    /// wood too until one of its practices is highlighted.
    private func drawWood(of ring: TreeRing, outer: Double, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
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
    private func drawLatewood(of ring: TreeRing, outer: Double, quiet: Double, in context: inout GraphicsContext,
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
    private func drawGrain(of ring: TreeRing, outer: Double, quiet: Double, in context: inout GraphicsContext,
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

    private func drawMarks(_ marks: [Double], of ring: TreeRing, opacity: Double, in context: inout GraphicsContext,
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
            let shown = segment(of: ring, at: fraction).map { 1 - muted($0) } ?? 1
            guard shown > 0 else { continue }
            let p = wobble.point(center: center, radius: inner + (outer - inner) * depth,
                                 angle: wobble.angle(fraction), seed: ring.seed)
            context.fill(Path(ellipseIn: CGRect(x: p.x - dot / 2, y: p.y - dot / 2, width: dot, height: dot)),
                         with: .color(Wood.mark.opacity(0.8 * shown)))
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
        if growth.isEmpty {
            return String(localized: "A seedling. Your first ring will grow here.", comment: "VoiceOver, the tree: a tree with no ring yet")
        }
        let recent = growth.filter { $0.span == .sit }.count
        let months = growth.filter { $0.span == .month }.count
        let years = growth.filter { $0.span == .year }.count
        var parts = [Format.count(recent, .recentSit)]
        if months > 0 { parts.append(Format.count(months, .olderMonth)) }
        if years > 0 { parts.append(Format.count(years, .earlierYear)) }
        let lit = highlight.map { group in growth.filter { $0.segments.contains { $0.group == group } }.count }
        let rings = parts.formatted(.list(type: .and, width: .narrow))
        guard let lit else {
            return String(localized: "A tree of \(rings).", comment: "VoiceOver, the tree: its rings, e.g. 'A tree of 12 recent sits, 3 older months'")
        }
        return String(localized: "A tree of \(rings). \(Format.count(lit, .ring)) highlighted.",
                      comment: "VoiceOver, the tree: its rings, then how many a chosen practice lit, e.g. 'A tree of 12 recent sits, 3 older months. 4 rings highlighted.'")
    }
}

/// Keeps the tree square, unless it's to fill its frame.
private struct Squared: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active { content.aspectRatio(1, contentMode: .fit) } else { content }
    }
}

/// Today's waiting line, glinting at the page's breath: brightest at the top of the in-breath.
private struct WaitingGlint: ViewModifier {
    let breath: [TreeBreath.Step]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion || breath.isEmpty {
            content.opacity(0.7)
        } else {
            content
                .keyframeAnimator(initialValue: 0.35, repeating: true) { view, opacity in
                    view.opacity(opacity)
                } keyframes: { _ in
                    KeyframeTrack {
                        for step in breath {
                            CubicKeyframe(0.35 + 0.65 * (step.scale - 1) / (TreeBreath.swell - 1), duration: step.seconds)
                        }
                    }
                }
                .id(breath)
        }
    }
}

/// Lays the end grain over a lifelike slice, worked out from where its pith and bark fall in the frame.
private struct WoodGrain: ViewModifier {
    let active: Bool
    let outermost: Double
    let rings: [TreeRing]
    let shape: TrunkShape
    let reserve: Double
    let viewport: TreeViewport
    let seed: Double

    func body(content: Content) -> some View {
        if active {
            let (outermost, rings, shape, reserve, viewport, seed) = (outermost, rings, shape, reserve, viewport, seed)
            content.visualEffect { content, proxy in
                let size = proxy.size
                let scale = TreeRingView.scale(size: size, rings: rings, shape: shape, reserve: reserve)
                let radius = (outermost * scale + max(1.5, min(size.width, size.height) * 0.012)) * viewport.zoom
                let center = CGPoint(x: size.width / 2 + viewport.offset.width, y: size.height / 2 + viewport.offset.height)
                return content.colorEffect(ShaderLibrary.woodGrain(.float2(center), .float(radius), .float(seed), .float(1)))
            }
        } else {
            content
        }
    }
}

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
