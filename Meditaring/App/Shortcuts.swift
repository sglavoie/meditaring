import AppIntents

/// Siri phrases and the Shortcuts app's tile; any of them can also go on the Action button.
struct MeditaringShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartSitIntent(),
                    phrases: [
                        "Begin a sit in \(.applicationName)",
                        "Start a sit in \(.applicationName)",
                        "Meditate with \(.applicationName)",
                        "Begin \(\.$practice) in \(.applicationName)",
                        "Start \(\.$practice) in \(.applicationName)",
                    ],
                    shortTitle: "Begin a Sit",
                    systemImageName: "circle.circle")
    }
}
