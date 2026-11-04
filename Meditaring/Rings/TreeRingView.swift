import SwiftUI

/// A cross-section of the meditator's tree: one ring per sit, catches as small dark marks,
/// and thin dormant lines where days went by. Nothing is ever taken away.
struct TreeRingView: View {
    var rings: [TreeRing]
    /// When set, rings of every other group fade back so this group's stand out.
    var highlight: String? = nil

    /// Roughly five daily five-minute sits.
    private static let youngTreeRadius = 30.0

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outermost = rings.last?.outer ?? RingLayout.pithRadius
            let bark = max(1.5, min(size.width, size.height) * 0.012)
            // A young tree is drawn at its true size so it visibly grows; it only fills the frame later.
            let displayed = max(outermost, Self.youngTreeRadius)
            let scale = (min(size.width, size.height) / 2 - bark) / (displayed * (1 + Wobble.maxShape))

            for ring in rings.reversed() {
                let outer = Wobble.path(center: center, radius: ring.outer * scale, seed: ring.seed)
                let muted = ring.kind == .growth && highlight != nil && ring.group != highlight
                context.fill(outer, with: .color(muted ? Wood.faded : Wood.band(for: ring)))
                if ring.kind == .growth {
                    let edge = max(0.4, ring.width * scale * 0.12)
                    context.stroke(outer, with: .color(Wood.latewood.opacity(muted ? 0.25 : 1)), lineWidth: edge)
                    if !muted {
                        drawMarks(of: ring, in: &context, center: center, scale: scale)
                    }
                }
            }

            let pith = Wobble.path(center: center, radius: RingLayout.pithRadius * scale, seed: 0)
            context.fill(pith, with: .color(Wood.pith))
            if let last = rings.last {
                let rim = Wobble.path(center: center, radius: last.outer * scale + bark / 2, seed: last.seed)
                context.stroke(rim, with: .color(Wood.bark), lineWidth: bark)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    private func drawMarks(of ring: TreeRing, in context: inout GraphicsContext, center: CGPoint, scale: Double) {
        guard !ring.marks.isEmpty else { return }
        let lineWidth = max(0.6, ring.width * scale * 0.18)
        for fraction in ring.marks {
            let angle = -Double.pi / 2 + 2 * .pi * fraction
            let from = Wobble.point(center: center, radius: (ring.inner + ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            let to = Wobble.point(center: center, radius: (ring.outer - ring.width * 0.2) * scale, angle: angle, seed: ring.seed)
            var tick = Path()
            tick.move(to: from)
            tick.addLine(to: to)
            context.stroke(tick, with: .color(Wood.mark), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }
    }

    private var accessibilityText: String {
        let sits = rings.filter { $0.kind == .growth }
        let returns = sits.reduce(0) { $0 + $1.marks.count }
        if sits.isEmpty { return "A seedling. Your first ring will grow here." }
        let lit = highlight.map { group in sits.filter { $0.group == group }.count }
        return "Tree with \(sits.count) rings and \(returns) returns marked"
            + (lit.map { ", \($0) of them highlighted." } ?? ".")
    }
}

/// The tree's shared, slightly irregular outline, so rings stay roughly concentric like real wood.
private enum Wobble {
    static let maxShape = 0.05

    static func radius(_ r: Double, angle a: Double, seed: UInt64) -> Double {
        let shape = 0.025 * sin(2 * a + 1.3) + 0.015 * sin(3 * a + 0.4) + 0.008 * sin(5 * a + 2.1)
        let ringPhase = Double(seed % 6283) / 1000
        return r * (1 + shape + 0.003 * sin(7 * a + ringPhase))
    }

    static func point(center: CGPoint, radius r: Double, angle a: Double, seed: UInt64) -> CGPoint {
        let rr = radius(r, angle: a, seed: seed)
        return CGPoint(x: center.x + rr * cos(a), y: center.y + rr * sin(a))
    }

    static func path(center: CGPoint, radius r: Double, seed: UInt64) -> Path {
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
    static func band(for ring: TreeRing) -> Color {
        guard ring.kind == .growth else { return dormant }
        let base = earlywood(for: ring.mode)
        let shade = Double(ring.seed % 97) / 97 * 0.06 - 0.03
        return Color(red: base.r + shade, green: base.g + shade, blue: base.b + shade)
    }

    private static func earlywood(for mode: SessionMode?) -> (r: Double, g: Double, b: Double) {
        switch mode {
        case .natural, nil: (0.87, 0.74, 0.56)   // pale ash
        case .cyclicSigh: (0.80, 0.58, 0.44)     // cherry
        case .box: (0.80, 0.72, 0.46)            // oak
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
