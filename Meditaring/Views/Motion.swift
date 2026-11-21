import SwiftUI

/// How things move, in four kinds, so a timing is chosen for what it means rather than picked by
/// eye one view at a time. Choreographed scenes (night falling over a sit, the summary's dawn and
/// ring, the launch ripple, a year told) keep their own named timings beside their views; everything
/// else moves as one of these. See Design/PRINCIPLES.md.
enum Motion {
    /// A touch answered: a press, a ring picked, a knob let go. Quick enough to feel like the
    /// finger did it.
    static let respond = Animation.easeOut(duration: 0.2)
    /// Something a hand moved into place: the length pill, a page dot, a chip. A little give, no bounce
    /// to speak of.
    static let place = Animation.spring(duration: 0.35, bounce: 0.15)
    /// What's on screen changing in place: a caption's words, a highlight, a sit's recipe, a page
    /// turned by a tap.
    static let change = Animation.easeInOut(duration: 0.45)
    /// A line the app says, coming in or going: the line under the tree, the words on the sit
    /// screen. Slow enough to read as said, not flashed.
    static let speak = Animation.easeInOut(duration: 0.8)
}

/// How a resting tree breathes: the practice's own breath when it's paced, otherwise the cyclic
/// sigh as it's set, so the home screen already moves at the pace the sit will. The swell is
/// small but seen, about 2%: under 1% it was there only for someone who knew to look. A box
/// breath's holds hold still.
enum TreeBreath {
    /// How much the tree swells at the top of a breath.
    static let swell = 1.022

    /// One step of the breath: the scale it reaches and how long it takes to get there.
    struct Step: Hashable {
        var scale: Double
        var seconds: Double
    }

    /// The breath the tree of `mode` follows: its own pattern if it has one, else the sigh.
    static func steps(mode: SessionMode?, sigh: SighTiming, box: BoxTiming) -> [Step] {
        let pattern = mode.flatMap { $0.pattern(box: box, sigh: sigh) } ?? .cyclicSigh(sigh)
        return steps(pattern)
    }

    /// The breath light's shape, in scale: a sigh's first inhale swells most of the way and its
    /// top-up the rest; a hold keeps where the breath left off.
    static func steps(_ pattern: BreathPattern) -> [Step] {
        let topsUp = pattern.steps.contains { $0.phase == .topUp }
        var level = 0.0
        return pattern.steps.map { step in
            switch step.phase {
            case .inhale: level = topsUp ? 0.8 : 1
            case .topUp: level = 1
            case .exhale: level = 0
            default: break
            }
            return Step(scale: 1 + (swell - 1) * level, seconds: step.seconds)
        }
    }
}
