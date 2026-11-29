import SwiftUI

/// One return answered on the glass: a gold ring spreading from the finger and fading. A return
/// taken back is answered more quietly, with a faint dot that fades where it is.
struct TapRipple: Identifiable {
    enum Kind { case ring, undo }

    let id = UUID()
    var point: CGPoint
    var kind = Kind.ring
}

/// The ripples of the latest returns, each removed once it has faded. Only seen with eyes open;
/// with them closed, the chime or the taps carry the return as before.
struct TapRipplesView: View {
    @Binding var ripples: [TapRipple]

    var body: some View {
        ZStack {
            ForEach(ripples) { ripple in
                let faded = { ripples.removeAll { $0.id == ripple.id } }
                switch ripple.kind {
                case .ring: RippleRing(point: ripple.point, onFaded: faded)
                case .undo: UndoDot(point: ripple.point, onFaded: faded)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct RippleRing: View {
    let point: CGPoint
    let onFaded: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spread = false

    private static let seconds = 1.6

    var body: some View {
        Circle()
            .stroke(Palette.nowPale.opacity(spread ? 0 : 0.4), lineWidth: spread ? 1 : 3)
            .frame(width: 160, height: 160)
            // With Reduce Motion it fades where it is rather than spreading.
            .scaleEffect(reduceMotion ? 0.3 : (spread ? 1 : 0.08))
            .position(point)
            .task {
                withAnimation(.easeOut(duration: Self.seconds)) { spread = true }
                try? await Task.sleep(for: .seconds(Self.seconds))
                onFaded()
            }
    }
}

/// A return taken back: a small, dim dot that fades away where the finger landed, without spreading.
private struct UndoDot: View {
    let point: CGPoint
    let onFaded: () -> Void
    @State private var faded = false

    private static let seconds = 1.0

    var body: some View {
        Circle()
            .fill(Palette.nowPale.opacity(faded ? 0 : 0.3))
            .frame(width: 10, height: 10)
            .position(point)
            .task {
                withAnimation(.easeOut(duration: Self.seconds)) { faded = true }
                try? await Task.sleep(for: .seconds(Self.seconds))
                onFaded()
            }
    }
}

/// The sit opens as the app does: a drop falls into still water and its rings spread out past
/// the edges of the screen as the night settles.
struct OpeningRipple: View {
    let onFinish: () -> Void
    @State private var spread = false

    private static let seconds = 3.2

    var body: some View {
        GeometryReader { proxy in
            let side = max(proxy.size.width, proxy.size.height) * 1.2
            ZStack {
                Circle()
                    .stroke(Palette.nowPale.opacity(spread ? 0 : 0.35), lineWidth: spread ? 1 : 4)
                    .scaleEffect(spread ? 1 : 0.02)
                Circle()
                    .stroke(MarkColor.mist.opacity(spread ? 0 : 0.18), lineWidth: 1.5)
                    .scaleEffect(spread ? 0.7 : 0.01)
            }
            .frame(width: side, height: side)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            // After the night has begun to fall, so the ripple spreads on dark water.
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.easeOut(duration: Self.seconds)) { spread = true }
            try? await Task.sleep(for: .seconds(Self.seconds))
            onFinish()
        }
    }
}
