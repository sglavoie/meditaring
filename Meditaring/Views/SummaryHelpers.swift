import SwiftUI

/// "You came back 7 times", counting up as the growing ring reaches each return.
struct ReturnsLine: View, @MainActor Animatable {
    let returns: Int
    let marks: [Double]
    var growth: Double
    /// Called with each return the ring reaches, counting from 1, as it's reached.
    var onReach: (Int) -> Void = { _ in }

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    /// The returns the ring has reached so far: all of them once it's grown, or with no ring to grow.
    private var shown: Int {
        guard growth < 1, marks.count == returns else { return returns }
        return marks.filter { $0 <= growth }.count
    }

    var body: some View {
        Group {
            switch returns {
            case 0: Text("A quiet sit, with no returns marked.", comment: "Summary, beside the ring: a sit with no returns")
            case 1: Text("You came back once. That moment of noticing is the practice.", comment: "Summary, beside the ring: a sit with one return")
            default:
                Text("You came back \(Text(Format.number(shown)).monospacedDigit()) times. Each one is the practice.", comment: "Summary, beside the ring: a sit's returns, more than one; the number counts up as the ring grows")
            }
        }
        .contentTransition(.numericText(value: Double(shown)))
        // Always on as many lines as it needs: with the rating below it, a short screen would
        // otherwise cut it to one line ("Each one is t…").
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: shown) { old, new in
            guard growth < 1, new > old else { return }
            onReach(new)
        }
        .accessibilityLabel(Self.final(returns))
    }

    private static func final(_ returns: Int) -> String {
        switch returns {
        case 0: String(localized: "A quiet sit, with no returns marked.", comment: "Summary, beside the ring: a sit with no returns")
        case 1: String(localized: "You came back once. That moment of noticing is the practice.", comment: "Summary, beside the ring: a sit with one return")
        default: String(localized: "You came back \(Format.number(returns)) times. Each one is the practice.", comment: "Summary, beside the ring: a sit's returns, more than one; the number counts up as the ring grows")
        }
    }
}

/// A tree's very first ring begins as the app does: a drop falls into still water where the pith
/// will be, and a gold ripple spreads out from it as the wood appears.
struct FirstDrop: View {
    let sown: Bool

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Circle()
                    .strokeBorder(Wood.glow, lineWidth: 2)
                    .frame(width: side * (sown ? 1.3 : 0.04), height: side * (sown ? 1.3 : 0.04))
                    .opacity(sown ? 0 : 0.9)
                Circle()
                    .fill(Wood.glow)
                    .frame(width: 8, height: 8)
                    .offset(y: sown ? 0 : -side * 0.35)
                    .opacity(sown ? 0 : 1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .animation(.easeOut(duration: 1.6), value: sown)
        }
        .allowsHitTesting(false)
    }
}

/// Moves and scales a view from where it's laid out to another frame on screen.
struct CarriedHome: ViewModifier {
    let from: CGRect
    let to: CGRect?

    func body(content: Content) -> some View {
        let scale = to.map { from.width > 0 ? $0.width / from.width : 1 } ?? 1
        content
            .scaleEffect(scale)
            .offset(x: to.map { $0.midX - from.midX } ?? 0, y: to.map { $0.midY - from.midY } ?? 0)
    }
}
