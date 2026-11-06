import SwiftUI
import UIKit

extension View {
    /// Keeps a sideways drag that starts on this view from turning the home screen's page.
    /// A row of chips inside the paged trees scrolls on its own, but once it reaches its end
    /// the pager would take the rest of the drag, and you'd land on the next practice by mistake.
    func holdsPages() -> some View {
        gesture(PageHold())
    }
}

/// A pan that the pager's own pan has to wait on. It succeeds on any drag that starts here,
/// so the pager never moves, while scroll views inside still scroll alongside it. A tap
/// doesn't move, so it fails and the pager is free again; buttons inside still take taps.
private struct PageHold: UIGestureRecognizerRepresentable {
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.cancelsTouchesInView = false
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {}

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        /// The paged `TabView` is a collection view; the scroll views inside it aren't.
        private func isPager(_ other: UIGestureRecognizer) -> Bool {
            other.view is UICollectionView
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            isPager(other)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            !isPager(other)
        }
    }
}
