import SwiftUI

extension View {
    /// Marks a settings row whose setting differs from the app's own, or that opens a page holding
    /// one: a small dot in the row's leading margin, like an unread message's, and "changed" after
    /// the row's own label for VoiceOver. `SettingChanges` decides what counts.
    func changedMark(_ changed: Bool) -> some View {
        modifier(ChangedMark(changed: changed))
    }
}

private struct ChangedMark: ViewModifier {
    let changed: Bool

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .leading) {
                if changed {
                    Circle()
                        .fill(Palette.accent)
                        .frame(width: 6, height: 6)
                        // Into the margin the form leaves before every row, clear of the row's icon
                        // (the widest, Sound & haptics', reaches a little past its frame).
                        .offset(x: -16)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
            }
            .accessibilityLabel { label in
                label
                if changed {
                    Text("changed", comment: "VoiceOver, Settings: said after a row whose setting differs from the app's own, or that opens a page holding one")
                }
            }
    }
}

/// What's changed, kept fresh for rows that mark settings held on other pages: read again whenever
/// the defaults change, whichever page, or another phone through settings sync, changed them.
@MainActor
@Observable
final class SettingsWatch {
    private var version = 0
    @ObservationIgnored nonisolated(unsafe) private var observer: NSObjectProtocol?

    init() {
        observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: UserDefaults.standard, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.version += 1 }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    var changes: SettingChanges {
        _ = version
        return SettingChanges()
    }
}
