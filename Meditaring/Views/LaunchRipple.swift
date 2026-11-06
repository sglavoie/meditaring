import SwiftUI

/// The opening animation: a drop falls into still water, the gold ring ripples out, and the
/// outer ripple carries the thought out to rest in the gap, leaving the mark.
///
/// Positions are in the mark's own 100-unit square, as in Design/Logo/mark.svg. Its first frame
/// is the static launch screen (the `LaunchDrop` image on `LaunchBackground`), so the two meet
/// without a jump.
enum LaunchRipple {
    /// When the last piece comes to rest.
    static let duration = 1.8
    /// The mark's side in points, on screen and in the launch image.
    static let side: CGFloat = 168

    /// One element at one moment: how far it has moved down, its scale and its opacity.
    struct Piece: Equatable {
        var offset = 0.0
        var scale = 1.0
        var opacity = 1.0
    }

    struct Frame: Equatable {
        var drop = Piece()
        var splash = Piece()
        var gold = Piece()
        var outer = Piece()
        var dot = Piece()
    }

    /// The drop starts this far below the gap, hanging above the centre.
    static let dropStart = 14.0

    private static let easeOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0), endControlPoint: UnitPoint(x: 0.58, y: 1))
    private static let fall = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.55, y: 0), endControlPoint: UnitPoint(x: 0.85, y: 0.4))
    private static let spread = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.6), endControlPoint: UnitPoint(x: 0.3, y: 1))
    private static let ring = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.3, y: 1))
    private static let carry = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.7), endControlPoint: UnitPoint(x: 0.2, y: 1))

    /// How far through a stretch of the animation `t` is, from 0 to 1.
    private static func progress(_ t: Double, from start: Double, lasting length: Double) -> Double {
        min(max((t - start) / length, 0), 1)
    }

    /// Where every piece is `t` seconds in.
    static func frame(at t: Double) -> Frame {
        var frame = Frame()

        // The drop dips a little, falls to the centre, and sinks in.
        let d = progress(t, from: 0, lasting: 0.9)
        if d < 0.18 {
            frame.drop.offset = dropStart - 5 * easeOut.value(at: d / 0.18)
        } else if d < 0.62 {
            frame.drop.offset = dropStart - 5 + 29 * fall.value(at: (d - 0.18) / 0.44)
        } else {
            let sink = easeOut.value(at: (d - 0.62) / 0.38)
            frame.drop.offset = 38
            frame.drop.scale = 1 - 0.8 * sink
            frame.drop.opacity = 1 - sink
        }

        // A faint splash spreads past everything and fades.
        if t >= 0.55 {
            let s = spread.value(at: progress(t, from: 0.55, lasting: 1.2))
            frame.splash = Piece(scale: 0.2 + 2.2 * s, opacity: 0.6 * (1 - s))
        } else {
            frame.splash.opacity = 0
        }

        // The gold ring ripples out just past its place and settles.
        let g = progress(t, from: 0.6, lasting: 0.8)
        if g < 0.6 {
            let e = ring.value(at: g / 0.6)
            frame.gold = Piece(scale: 1.1 * e, opacity: e)
        } else {
            frame.gold = Piece(scale: 1.1 - 0.1 * ring.value(at: (g - 0.6) / 0.4))
        }

        // The outer ripple spreads and carries the thought on its gap, out to rest.
        let o = progress(t, from: 0.8, lasting: 1)
        let spreadOut = carry.value(at: o)
        let shown = o < 0.25 ? carry.value(at: o / 0.25) : 1
        frame.outer = Piece(scale: 0.3 + 0.7 * spreadOut, opacity: shown)
        // The gap sits at 38 × scale from the centre, so the dot is 38 × (1 − scale) below it.
        frame.dot = Piece(offset: 38 * 0.7 * (1 - spreadOut), scale: 0.5 + 0.5 * spreadOut, opacity: shown)
        return frame
    }

    /// The mark at rest, as on the icon.
    static let rest = frame(at: duration)
}

/// Draws one frame of the launch ripple in a square.
struct LaunchRippleMark: View {
    var frame: LaunchRipple.Frame

    var body: some View {
        Canvas { context, size in
            let u = min(size.width, size.height) / 100
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: (size.width - 100 * u) / 2 + x * u, y: (size.height - 100 * u) / 2 + y * u)
            }
            func ring(radius: Double, scale: Double) -> Path {
                let r = radius * scale * u
                let c = point(50, 50)
                return Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
            }
            func dot(_ piece: LaunchRipple.Piece) {
                guard piece.opacity > 0 else { return }
                let c = point(50, 12 + piece.offset)
                let r = 5.4 * piece.scale * u
                context.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(MarkColor.gold.opacity(piece.opacity)))
            }

            let splash = frame.splash
            if splash.opacity > 0 {
                context.stroke(ring(radius: 19, scale: splash.scale),
                               with: .color(MarkColor.mist.opacity(splash.opacity)), lineWidth: 1.2 * splash.scale * u)
            }

            let outer = frame.outer
            if outer.opacity > 0 {
                // The open ring runs clockwise from the right end of the gap round to its left end.
                var arc = Path()
                arc.addArc(center: point(50, 50), radius: 38 * outer.scale * u,
                           startAngle: .degrees(-73), endAngle: .degrees(253), clockwise: false)
                context.stroke(arc, with: .color(MarkColor.mist.opacity(outer.opacity)),
                               style: StrokeStyle(lineWidth: 5 * outer.scale * u, lineCap: .round))
            }

            let gold = frame.gold
            if gold.opacity > 0, gold.scale > 0 {
                context.stroke(ring(radius: 19, scale: gold.scale),
                               with: .color(MarkColor.gold.opacity(gold.opacity)), lineWidth: 4.4 * gold.scale * u)
            }

            dot(frame.drop)
            dot(frame.dot)
        }
        .frame(width: LaunchRipple.side, height: LaunchRipple.side)
        .accessibilityHidden(true)
    }
}

/// The ripple plays in full on the first cold start of a day. Later the same day it would only
/// stand between the meditator and a sit, so the launch screen's drop just fades.
enum LaunchPolicy {
    static let lastFullKey = "launchRipple.lastFull"

    static func playsInFull(lastFull: Date?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        lastFull.map { !calendar.isDate($0, inSameDayAs: now) } ?? true
    }

    /// Whether this launch plays the ripple, noting it when it does.
    @MainActor static func thisLaunch(defaults: UserDefaults = .standard) -> Bool {
        let lastFull = defaults.object(forKey: lastFullKey) as? Date
        guard playsInFull(lastFull: lastFull) else { return false }
        defaults.set(Date.now, forKey: lastFullKey)
        return true
    }
}

/// Covers the app on a cold start, plays the ripple, then fades away to the home screen and
/// calls `onFinish` to be removed. A tap skips ahead to the fade; with Reduce Motion on, the
/// mark simply shows and fades. When `full` is off, the drop of the launch screen fades at once.
struct LaunchRippleOverlay: View {
    var full = true
    var onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the ripple started: set as the overlay first appears, the same moment its timer starts.
    @State private var start: Date?
    @State private var fading = false

    private static let fade = 0.5

    /// How long the first frame holds still, so the system has finished fading out the launch
    /// screen (the same picture) before anything moves.
    private static let lead = 0.3
    /// How long the mark rests before the home screen takes over.
    private static let hold = 0.35

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || !full)) { timeline in
            let t = !full ? 0 : reduceMotion ? LaunchRipple.duration
                : start.map { timeline.date.timeIntervalSince($0) - Self.lead } ?? 0
            LaunchRippleMark(frame: t >= LaunchRipple.duration ? LaunchRipple.rest : LaunchRipple.frame(at: t))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MarkColor.night)
        .ignoresSafeArea()
        .scaleEffect(fading ? 1.05 : 1)
        .opacity(fading ? 0 : 1)
        .contentShape(Rectangle())
        .onTapGesture { fadeOut() }
        // Once fading, taps go through to the home screen underneath.
        .allowsHitTesting(!fading)
        .accessibilityHidden(true)
        .task {
            start = .now
            let wait = !full ? 0.05 : reduceMotion ? 0.4 : Self.lead + LaunchRipple.duration + Self.hold
            try? await Task.sleep(for: .seconds(wait))
            fadeOut()
        }
    }

    private func fadeOut() {
        guard !fading else { return }
        withAnimation(.easeOut(duration: Self.fade)) { fading = true }
        Task {
            try? await Task.sleep(for: .seconds(Self.fade))
            onFinish()
        }
    }
}

#Preview {
    LaunchRippleOverlay {}
}
