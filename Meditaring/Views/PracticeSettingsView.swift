import SwiftUI

/// One practice's own settings, opened from the gear on its page. Each practice keeps its own.
struct PracticeSettingsView: View {
    let mode: SessionMode
    @Environment(\.dismiss) private var dismiss
    @AppStorage private var sound: BackgroundSound
    @AppStorage private var minuteBells: Bool
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @State private var preview = SoundPreview()
    @State private var listening = false

    init(mode: SessionMode) {
        self.mode = mode
        _sound = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    choice(.off)
                } header: {
                    Text("Background sound")
                }
                Section("Noise") {
                    ForEach(BackgroundSound.Kind.noises) { choice($0) }
                }
                Section {
                    ForEach(BackgroundSound.Kind.tones) { choice($0) }
                } header: {
                    Text("Tones")
                }
                Section {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $sound.volume, in: 0.05...1)
                            .accessibilityLabel("Background sound volume")
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                    Button(listening ? "Stop listening" : "Listen",
                           systemImage: listening ? "stop.fill" : "play.fill") {
                        listening.toggle()
                    }
                } header: {
                    Text("Volume")
                } footer: {
                    Text(soundFooter)
                }
                .disabled(sound.kind == .off)
                Section {
                    Toggle(isOn: $minuteBells) {
                        Label("Bell each minute", systemImage: "bell")
                    }
                    .accessibilityHint("Rings a soft bell at every minute of the sit, or taps gently when sits are silent.")
                } header: {
                    Text("Bells")
                } footer: {
                    Text("A soft, low bell marks every whole minute from the first breath. A silent sit feels one soft tap instead.")
                }
            }
            .navigationTitle("\(mode.title) settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .onChange(of: listening) { _, on in on ? preview.play(sound) : preview.stop() }
        .onChange(of: sound) { _, sound in
            if sound.kind == .off { listening = false } else { preview.update(sound) }
        }
        .onDisappear { preview.stop() }
    }

    private var soundFooter: String {
        var text = "It starts with the sit, swelling in over a few seconds, and fades away under the closing bell, or plays on if you keep sitting. It fades out and back in around a pause."
        if hapticsOnly {
            text += " Haptics only is on in Settings, so sits are silent and this sound won't play."
        }
        return text
    }

    private func choice(_ kind: BackgroundSound.Kind) -> some View {
        Button {
            sound.kind = kind
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title)
                        .foregroundStyle(.primary)
                    if let detail = kind.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if sound.kind == kind {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(sound.kind == kind ? .isSelected : [])
    }
}

#Preview {
    PracticeSettingsView(mode: .natural)
}
