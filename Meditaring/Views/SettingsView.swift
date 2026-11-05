import SwiftUI

/// App-wide settings, opened from the tree of all practice.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel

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
                    SitScreenText(
                        prompt: "in through the nose",
                        showHint: showHint,
                        promptOpacity: restingPrompt,
                        hintOpacity: dims ? SitTextBrightness.hint(forPrompt: level) : SitTextBrightness.brightHint
                    )
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .listRowInsets(EdgeInsets())
                    .accessibilityElement()
                    .accessibilityLabel("Preview of the sit screen")
                    Toggle(isOn: $showHint) {
                        Label("Show tap hint", systemImage: "hand.tap")
                    }
                    Toggle(isOn: $dims.animation()) {
                        Label("Dim text during a sit", systemImage: "moon")
                    }
                    if dims {
                        HStack {
                            Image(systemName: "sun.min")
                                .foregroundStyle(.secondary)
                            Slider(value: $level, in: SitTextBrightness.levelRange)
                                .accessibilityLabel("Dimmed text brightness")
                            Image(systemName: "sun.max")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Sit screen")
                } footer: {
                    Text("The preview shows the screen as it looks for most of a sit. The text starts bright for the first \(Int(SitTextBrightness.brightSeconds)) seconds, then fades to the level set here. Turn dimming off if your screen is already dim. The tap hint (\"Tap anywhere… Two-finger tap to pause\") can go once you know the gestures.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private var restingPrompt: Double {
        dims ? level : SitTextBrightness.brightPrompt
    }

    private func binding(for mode: SessionMode) -> Binding<Bool> {
        Binding { practices.isEnabled(mode) } set: { practices.set(mode, enabled: $0) }
    }
}

#Preview {
    SettingsView()
}
