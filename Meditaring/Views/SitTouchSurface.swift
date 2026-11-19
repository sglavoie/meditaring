import SwiftUI
import UIKit

/// The sit screen's touch surface: one finger marks a return, two fingers pause. With a mouse or
/// trackpad, on a Mac or an iPad, a click marks a return and a secondary click pauses.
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
        // A right click, or a two-finger click on a trackpad, which no tap recognizer sees.
        let secondary = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.secondaryClicked(_:)))
        secondary.buttonMaskRequired = .secondary
        view.addGestureRecognizer(secondary)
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

        @objc func secondaryClicked(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            surface.onTwoFingerTap()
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

/// The sit screen from a keyboard, on a Mac or an iPad with one: the space bar marks a return and
/// Escape pauses. Buttons nobody sees, there only for their shortcuts.
struct SitKeys: View {
    let onReturn: () -> Void
    let onPause: () -> Void

    var body: some View {
        ZStack {
            Button("", action: onReturn).keyboardShortcut(.space, modifiers: [])
            Button("", action: onPause).keyboardShortcut(.cancelAction)
        }
        .buttonStyle(.plain)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}
