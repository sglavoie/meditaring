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

    var wobble: Wobble { Wobble(shape: shape) }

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

    nonisolated static func bark(_ size: CGSize) -> Double { max(1.5, min(size.width, size.height) * 0.012) }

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
    var growingIndex: Int? {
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
    var grain: WoodGrain {
        let rings = Self.emphasize(self.rings, by: emphasis)
        return WoodGrain(active: lifelike, outermost: rings.last?.outer ?? RingLayout.pithRadius, rings: rings,
                         shape: shape, reserve: waiting, viewport: viewport,
                         seed: Double((self.rings.first?.seed ?? 0) % 997) / 9.97)
    }

    /// The newest ring, drawn clockwise from twelve o'clock as far as it has grown, its returns
    /// appearing as the ring reaches them.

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
