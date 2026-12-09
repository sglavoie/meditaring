import SwiftUI

/// Keeps the tree square, unless it's to fill its frame.
struct Squared: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active { content.aspectRatio(1, contentMode: .fit) } else { content }
    }
}

/// Today's waiting line, glinting at the page's breath: brightest at the top of the in-breath.
struct WaitingGlint: ViewModifier {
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
struct WoodGrain: ViewModifier {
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
