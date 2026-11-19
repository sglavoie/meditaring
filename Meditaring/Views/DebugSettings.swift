import SwiftUI

/// Opens a page inside Settings, or inside a practice's settings, without a finger on the glass,
/// for checking its layout from a script (`scripts/settings-capture.sh`). Pair it with
/// MEDITARING_DEBUG_TREE's `open=settings` or `open=practice`:
/// MEDITARING_DEBUG_SETTINGS="soundHaptics/returnSound" goes one page in, then the next.
/// MEDITARING_DEBUG_SCROLL=center, bottom or a fraction like 0.3 scrolls every form that far down,
/// to see the rest of a long page.
/// Debug builds only: a Release build ignores both.
enum DebugSettings {
    /// The pages to open, outermost first.
    static var path: [String] {
        #if DEBUG
        (ProcessInfo.processInfo.environment["MEDITARING_DEBUG_SETTINGS"] ?? "")
            .split(separator: "/").map(String.init)
        #else
        []
        #endif
    }

    /// How far down a form starts, 0 at the top to 1 at the bottom; nil leaves it at the top.
    static var scrollFraction: Double? {
        #if DEBUG
        switch ProcessInfo.processInfo.environment["MEDITARING_DEBUG_SCROLL"] {
        case "center": 0.5
        case "bottom": 1
        case let other?: Double(other).map { min(max($0, 0), 1) }
        case nil: nil
        }
        #else
        nil
        #endif
    }
}

extension View {
    /// Pushes the page MEDITARING_DEBUG_SETTINGS names at this `depth` of the path, once, when
    /// `destination` knows it. Inside a NavigationStack; nothing at all in a Release build.
    @ViewBuilder
    func debugSettingsPage(depth: Int, _ destination: @escaping (String) -> AnyView?) -> some View {
        #if DEBUG
        modifier(DebugSettingsPage(depth: depth, destination: destination))
        #else
        self
        #endif
    }
}

extension View {
    /// Scrolls the form this is on to MEDITARING_DEBUG_SCROLL's place once it's laid out. A form
    /// ignores `defaultScrollAnchor`, so this moves its scroll view itself. Nothing in Release.
    @ViewBuilder
    func debugScroll() -> some View {
        #if DEBUG
        if let fraction = DebugSettings.scrollFraction {
            background(DebugScroller(fraction: fraction))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG
/// An empty view behind the form that finds the form's scroll view and moves it.
private struct DebugScroller: UIViewRepresentable {
    let fraction: Double

    func makeUIView(context: Context) -> UIView {
        let view = WindowWatcher()
        view.isUserInteractionEnabled = false
        // A pushed page is made before it's in the window, so this waits until it's there.
        // Tried again a little later, as a push can lay its page out again once it lands.
        view.inWindow = { view in
            for delay in [1.2, 2.0, 2.8, 3.6] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { scroll(near: view) }
            }
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    private final class WindowWatcher: UIView {
        var inWindow: (UIView) -> Void = { _ in }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { inWindow(self) }
        }
    }

    /// The form's scroll view is the vertical collection view in the window lying closest to where
    /// this view lies.
    private func scroll(near view: UIView) {
        guard let window = view.window else { return }
        let frame = view.convert(view.bounds, to: window)
        // Vertical ones only: the trees' pages behind the sheet scroll sideways.
        let scrollView = Self.collectionViews(in: window)
            .filter { $0.contentSize.width <= $0.bounds.width + 1 }
            .min { distance($0, to: frame, in: window) < distance($1, to: frame, in: window) }
        guard let scrollView else { return }
        let bottom = scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - scrollView.bounds.height
        let top = -scrollView.adjustedContentInset.top
        scrollView.setContentOffset(CGPoint(x: 0, y: top + max(0, bottom - top) * fraction), animated: false)
    }

    private func distance(_ scrollView: UIView, to frame: CGRect, in window: UIWindow) -> CGFloat {
        let other = scrollView.convert(scrollView.bounds, to: window)
        return abs(other.minX - frame.minX) + abs(other.minY - frame.minY)
            + abs(other.width - frame.width) + abs(other.height - frame.height)
    }

    private static func collectionViews(in view: UIView) -> [UICollectionView] {
        (view as? UICollectionView).map { [$0] } ?? view.subviews.flatMap(collectionViews)
    }
}

private struct DebugSettingsPage: ViewModifier {
    let depth: Int
    let destination: (String) -> AnyView?
    @State private var page: String?
    @State private var opened = false

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $page) { destination($0) }
            .task {
                guard !opened else { return }
                opened = true
                let path = DebugSettings.path
                guard path.indices.contains(depth), destination(path[depth]) != nil else { return }
                try? await Task.sleep(for: .seconds(0.6))
                page = path[depth]
            }
    }
}
#endif
