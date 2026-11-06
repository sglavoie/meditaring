import SwiftUI
import UIKit

/// The sit screen's touch surface: one finger marks a return, two fingers pause.
///
/// The two taps are told apart by how many fingers touch, not by timing, so a return lands
/// the moment the finger lifts and a pause can't be half-triggered the way a long press can.
struct SitTouchSurface: UIViewRepresentable {
    /// Gets where the finger landed, so the screen can answer there.
    let onTap: (CGPoint) -> Void
    let onTwoFingerTap: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        // Without this the view only ever sees one touch, and a two-finger tap never arrives.
        view.isMultipleTouchEnabled = true
        // A one-finger tap fails as soon as a second finger lands, so a two-finger tap is never also a return.
        for touches in [1, 2] {
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
            tap.numberOfTouchesRequired = touches
            view.addGestureRecognizer(tap)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.surface = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(surface: self)
    }

    @MainActor
    final class Coordinator: NSObject {
        var surface: SitTouchSurface

        init(surface: SitTouchSurface) {
            self.surface = surface
        }

        @objc func tapped(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            if recognizer.numberOfTouchesRequired == 2 {
                surface.onTwoFingerTap()
            } else {
                surface.onTap(recognizer.location(in: recognizer.view))
            }
        }
    }
}
