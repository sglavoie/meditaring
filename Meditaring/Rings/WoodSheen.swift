import CoreMotion
import SwiftUI

/// Which way the phone leans, smoothed, for the light that plays over the wood. Shared, and only
/// running while some tree on screen wants it.
@MainActor
@Observable
final class TiltLight {
    static let shared = TiltLight()

    /// -1...1 each way: x as the phone tips right, y as its top tips back from how it's usually held.
    private(set) var lean = CGPoint.zero

    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var users = 0

    func retain() {
        users += 1
        guard users == 1, motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1 / 30
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let gravity = data?.gravity else { return }
            // A phone held to read leans back about 45°, gravity mostly down its length.
            let target = CGPoint(x: min(max(gravity.x * 1.6, -1), 1), y: min(max((gravity.y + 0.7) * 1.6, -1), 1))
            // Eased, so a trembling hand doesn't make the light shimmer.
            lean = CGPoint(x: lean.x + (target.x - lean.x) * 0.12, y: lean.y + (target.y - lean.y) * 0.12)
        }
    }

    func release() {
        users = max(0, users - 1)
        if users == 0 { motion.stopDeviceMotionUpdates() }
    }
}

extension EnvironmentValues {
    /// Whether a tree's light may follow the phone's lean: off while a sit covers the home screen.
    @Entry var woodLightFollowsTilt = true
}

/// Light on a cut and sanded slice: a soft highlight that slides across the wood as the phone
/// leans, and the rim falling a little into shade, so the slice reads as an object, not a drawing.
struct WoodSheen: View {
    let rings: [TreeRing]
    let shape: TrunkShape
    @Environment(\.woodLightFollowsTilt) private var follows
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var following = false

    private var live: Bool { follows && !reduceMotion && scenePhase == .active }

    var body: some View {
        // Read here rather than while drawing, so each change of lean redraws the light.
        let lean = following ? TiltLight.shared.lean : .zero
        // Blended onto the wood beneath, so the light brightens the wood rather than painting over it.
        ZStack {
            Canvas { context, size in
                guard let bounds = clip(&context, size) else { return }
                // Light from above and a little to the left, sliding opposite to the lean like a reflection.
                let light = CGPoint(x: bounds.minX + bounds.width * (0.34 - 0.3 * lean.x),
                                    y: bounds.minY + bounds.height * (0.28 - 0.3 * lean.y))
                context.fill(Path(bounds.insetBy(dx: -20, dy: -20)),
                             with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(0.7), location: 0),
                                                                    .init(color: .white.opacity(0.25), location: 0.45),
                                                                    .init(color: .clear, location: 1)]),
                                                   center: light, startRadius: 0, endRadius: bounds.width * 0.7))
            }
            .blendMode(.softLight)
            Canvas { context, size in
                guard let bounds = clip(&context, size) else { return }
                let center = CGPoint(x: bounds.midX, y: bounds.midY)
                context.fill(Path(bounds.insetBy(dx: -20, dy: -20)),
                             with: .radialGradient(Gradient(stops: [.init(color: .white, location: 0.7),
                                                                    .init(color: Color(white: 0.8), location: 1)]),
                                                   center: center, startRadius: 0, endRadius: bounds.width / 2))
            }
            .blendMode(.multiply)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: live, initial: true) { _, live in follow(live) }
        .onDisappear { follow(false) }
    }

    /// Keeps drawing to the slice itself, bark included; nil before the tree has a size.
    private func clip(_ context: inout GraphicsContext, _ size: CGSize) -> CGRect? {
        let outline = TreeRingView.outline(in: size, rings: rings, shape: shape)
        let bounds = outline.boundingRect
        guard bounds.width > 1 else { return nil }
        context.clip(to: outline)
        return bounds
    }

    private func follow(_ on: Bool) {
        guard on != following else { return }
        following = on
        on ? TiltLight.shared.retain() : TiltLight.shared.release()
    }
}
