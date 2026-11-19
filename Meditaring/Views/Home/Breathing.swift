import SwiftUI

/// A living thing moves: the tree swells and settles, barely, at the breath of its page (see
/// `TreeBreath`), so the home screen already moves at the pace the sit will.
struct Breathing: ViewModifier {
    let active: Bool
    let steps: [TreeBreath.Step]

    func body(content: Content) -> some View {
        if active {
            content
                .keyframeAnimator(initialValue: 1.0, repeating: true) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        for step in steps {
                            CubicKeyframe(step.scale, duration: step.seconds)
                        }
                    }
                }
                // A new timing starts the breath over at its own pace.
                .id(steps)
        } else {
            content
        }
    }
}
