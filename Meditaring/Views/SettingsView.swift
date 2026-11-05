import SwiftUI

/// App-wide settings, opened from the tree of all practice.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SessionView.showHintKey) private var showHint = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(SessionMode.allCases) { mode in
                        Toggle(isOn: binding(for: mode)) {
                            Label(mode.title, systemImage: mode.symbol)
                        }
                        .disabled(!practices.canDisable(mode))
                    }
                } header: {
                    Text("Practices")
                } footer: {
                    Text("A practice that's off has no page to swipe to. Its sits stay in the tree of all practice, and its own tree comes back when you turn it on again. One practice always stays on.")
                }
                Section {
                    Toggle(isOn: $hapticsOnly) {
                        Label("Haptics only", systemImage: "iphone.radiowaves.left.and.right")
                    }
                } header: {
                    Text("Cues")
                } footer: {
                    Text("Sits are silent: no drone, tones, chime or bell. The phone taps the breath, each return, and three firm taps when the time is up. Haptics need the screen on, so keep the phone unlocked during a sit.")
                }
                Section {
                    Toggle(isOn: $showHint) {
                        Label("Show tap hint", systemImage: "hand.tap")
                    }
                } header: {
                    Text("Sit screen")
                } footer: {
                    Text("Shows \"Tap anywhere when you notice you've drifted · Hold to end\" at the bottom of the screen during a sit. Turn it off once you know the gestures.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func binding(for mode: SessionMode) -> Binding<Bool> {
        Binding { practices.isEnabled(mode) } set: { practices.set(mode, enabled: $0) }
    }
}

#Preview {
    SettingsView()
}
