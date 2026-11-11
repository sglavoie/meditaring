import SwiftUI
import UIKit

extension UIWindow {
    /// SwiftUI has no shake event, so the window reports every shake it receives.
    override open func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: self)
        }
        super.motionEnded(motion, with: event)
    }
}

extension Notification.Name {
    static let deviceDidShake = Notification.Name("deviceDidShake")
}

/// What shaking the phone offers, as in Notes: undo the last sit, or redo the one just undone.
enum ShakeAction: Equatable {
    case undo(SitSnapshot)
    case redo(SitSnapshot)

    var title: String {
        switch self {
        case .undo: String(localized: "Undo Sit", comment: "Shake to undo: the alert's title, offering to remove the last sit")
        case .redo: String(localized: "Redo Sit", comment: "Shake to undo: the alert's title, offering to bring back the sit just undone")
        }
    }

    var button: String {
        switch self {
        case .undo: String(localized: "Undo", comment: "Shake to undo: the alert's button that removes the last sit")
        case .redo: String(localized: "Redo", comment: "Shake to undo: the alert's button that brings back the sit just undone")
        }
    }

    /// Undoing deletes a sit; redoing only puts one back.
    var role: ButtonRole? {
        if case .undo = self { .destructive } else { nil }
    }

    var message: String {
        switch self {
        case .undo(let sit): String(localized: "Removes your last sit (\(Self.describe(sit))) and its ring.", comment: "Shake to undo: the alert's message; the sit as its practice and length, 'Body scan, 10 min'")
        case .redo(let sit): String(localized: "Brings back the sit you undid (\(Self.describe(sit))) and its ring.", comment: "Shake to undo: the alert's message; the sit as its practice and length, 'Body scan, 10 min'")
        }
    }

    private static func describe(_ sit: SitSnapshot) -> String {
        String(localized: "\(sit.mode.title), \(Format.sitLength(seconds: sit.sitSeconds))", comment: "Shake to undo: a sit named in the alert's message, its practice and length: 'Body scan, 10 min'")
    }
}

extension View {
    /// Offers the system-style Undo or Redo prompt when the phone is shaken and `isAllowed` says
    /// this screen may. Follows the Shake to Undo setting in Accessibility.
    func shakeToUndoSit(session: SessionController, isAllowed: @escaping () -> Bool) -> some View {
        modifier(ShakeToUndoSit(session: session, isAllowed: isAllowed))
    }
}

private struct ShakeToUndoSit: ViewModifier {
    let session: SessionController
    let isAllowed: () -> Bool
    /// Taken when the phone is shaken, so the prompt describes what it will do.
    @State private var offer: ShakeAction?

    func body(content: Content) -> some View {
        content
            .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in
                guard UIAccessibility.isShakeToUndoEnabled, isAllowed() else { return }
                offer = session.shakeAction
            }
            .alert(offer?.title ?? "", isPresented: Binding { offer != nil } set: { if !$0 { offer = nil } },
                   presenting: offer) { action in
                Button("Cancel", role: .cancel) {}
                Button(action.button, role: action.role) {
                    switch action {
                    case .undo: session.undoLastSit()
                    case .redo: session.redoLastSit()
                    }
                }
            } message: { action in
                Text(action.message)
            }
    }
}
