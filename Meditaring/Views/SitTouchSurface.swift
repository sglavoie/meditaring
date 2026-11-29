import SwiftUI
import UIKit

/// The sit screen's touch surface: one finger marks a return, a double tap takes the last one
/// back, and two fingers pause. With a mouse or trackpad, on a Mac or an iPad, a click marks a
/// return, a double click takes it back and a secondary click pauses.
///
/// A return and a pause are told apart by how many fingers touch, not by timing, so a pause
/// can't be half-triggered the way a long press can. A return and an undo are told apart by
/// timing: a single tap waits the system's double-tap time to be sure no second tap follows, so
/// a double tap never counts its own first tap.
struct SitTouchSurface: UIViewRepresentable {
    /// Gets where the finger landed, so the screen can answer there.
    let onTap: (CGPoint) -> Void
    /// Also gets where the finger landed. Nil leaves double taps out, and a single tap lands at once.
    let onDoubleTap: ((CGPoint) -> Void)?
    let onTwoFingerTap: () -> Void

    init(onTap: @escaping (CGPoint) -> Void, onDoubleTap: ((CGPoint) -> Void)? = nil,
         onTwoFingerTap: @escaping () -> Void) {
        self.onTap = onTap
        self.onDoubleTap = onDoubleTap
        self.onTwoFingerTap = onTwoFingerTap
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        // Without this the view only ever sees one touch, and a two-finger tap never arrives.
        view.isMultipleTouchEnabled = true
        // A one-finger tap fails as soon as a second finger lands, so a two-finger tap is never also a return.
        // Set up once: a surface either takes double taps for its whole life or never does.
        let double = onDoubleTap.map { _ in
            let double = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.doubleTapped(_:)))
            double.numberOfTapsRequired = 2
            view.addGestureRecognizer(double)
            return double
        }
        for touches in [1, 2] {
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
            tap.numberOfTouchesRequired = touches
            if touches == 1, let double { tap.require(toFail: double) }
            view.addGestureRecognizer(tap)
        }
        // A right click, or a two-finger click on a trackpad, which no tap recognizer sees.
        let secondary = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.secondaryClicked(_:)))
        secondary.buttonMaskRequired = .secondary
        // The button mask alone doesn't stop this from taking a finger's touch as a plain tap,
        // and then it races the one-finger tap at every lift, and pauses the sit when it wins.
        // So it only hears a real secondary click.
        secondary.delegate = context.coordinator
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
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var surface: SitTouchSurface

        init(surface: SitTouchSurface) {
            self.surface = surface
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
            event.buttonMask.contains(.secondary)
        }

        @objc func secondaryClicked(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            surface.onTwoFingerTap()
        }

        @objc func doubleTapped(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            surface.onDoubleTap?(recognizer.location(in: recognizer.view))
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

/// The sit screen from a keyboard, on a Mac or an iPad with one: the space bar marks a return,
/// Command-Z takes the last one back, at once, Escape pauses and Command-Delete asks to discard
/// the sit. Buttons nobody sees, there only for their shortcuts.
struct SitKeys: View {
    let onReturn: () -> Void
    let onUndo: (() -> Void)?
    let onPause: () -> Void
    let onDiscard: (() -> Void)?

    init(onReturn: @escaping () -> Void, onUndo: (() -> Void)? = nil, onPause: @escaping () -> Void,
         onDiscard: (() -> Void)? = nil) {
        self.onReturn = onReturn
        self.onUndo = onUndo
        self.onPause = onPause
        self.onDiscard = onDiscard
    }

    var body: some View {
        ZStack {
            Button("", action: onReturn).keyboardShortcut(.space, modifiers: [])
            if let onUndo {
                Button("", action: onUndo).keyboardShortcut("z", modifiers: .command)
            }
            Button("", action: onPause).keyboardShortcut(.cancelAction)
            if let onDiscard {
                Button("", action: onDiscard).keyboardShortcut(.delete, modifiers: .command)
            }
        }
        .buttonStyle(.plain)
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
    }
}
