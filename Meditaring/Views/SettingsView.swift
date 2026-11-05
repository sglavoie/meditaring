import SwiftUI

/// App-wide settings, opened from the tree of all practice.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SessionController.keepSittingKey) private var keepSitting = false
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    ForEach(practices.ordered) { mode in
                        Toggle(isOn: binding(for: mode)) {
                            Label(mode.title, systemImage: mode.symbol)
                        }
                        .disabled(!practices.canDisable(mode))
                    }
                    .onMove { practices.move(fromOffsets: $0, toOffset: $1) }
                    if practices.hasCustomOrder {
                        Button("Reset order") { withAnimation { practices.resetOrder() } }
                    }
                } header: {
                    Text("Practices")
                } footer: {
                    Text("Touch and hold a practice, then drag it to change the order of the pages. A practice that's off has no page to swipe to. Its sits stay in the tree of all practice, and its own tree comes back when you turn it on again. One practice always stays on.")
                }
                Section {
                    ForEach(0..<SitLengths.count, id: \.self) { slot in
                        Stepper(value: $lengths[slot], in: SitLengths.range) {
                            LabeledContent("Length \(slot + 1)") {
                                Text(SitLengths.label(lengths[slot])).monospacedDigit()
                            }
                        }
                    }
                    Button("Reset to \(SitLengths.standard.map(String.init).joined(separator: " · ")) min") {
                        lengths = SitLengths()
                    }
                    .disabled(lengths == SitLengths())
                } header: {
                    Text("Sit lengths")
                } footer: {
                    Text("Every practice offers these four lengths. Each practice also has a custom length of its own, set on its page just before you begin.")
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
                    Toggle(isOn: $keepSitting) {
                        Label("Keep sitting after the bell", systemImage: "hourglass")
                    }
                } header: {
                    Text("When time is up")
                } footer: {
                    Text("The bell still rings, then the sit carries on unpaced for as long as you like: the cues stop and you breathe naturally. After a cyclic sigh or box breathing, this is a good way to sit longer than the breathwork itself. Taps still mark returns. To end it, tap with two fingers, then End sit. The extra time is counted in the sit and grows its ring. A sit carries on for up to \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, then ends on its own and is kept.")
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
                Section {
                    LabeledContent {
                        Text(iCloudStatus)
                    } label: {
                        Label("iCloud", systemImage: SitStore.syncing && SitStore.hasAccount ? "checkmark.icloud" : "icloud.slash")
                    }
                } header: {
                    Text("Your sits")
                } footer: {
                    Text(iCloudFooter)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private var iCloudStatus: String {
        if !SitStore.syncing { return "Off" }
        return SitStore.hasAccount ? "On" : "Signed out"
    }

    private var iCloudFooter: String {
        if !SitStore.syncing {
            return "Sits are kept on this phone only."
        }
        if !SitStore.hasAccount {
            return "Sign in to iCloud in the Settings app to back up your sits. Until then they're kept on this phone only."
        }
        return "Every sit is backed up to your iCloud and appears on each iPhone signed in to it, so a lost or new phone keeps your trees. Settings stay on each phone."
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
