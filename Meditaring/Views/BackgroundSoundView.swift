import SwiftUI

/// A practice's background sound, on a page of its own: the sound, how loud, and for how long.
struct BackgroundSoundView: View {
    let mode: SessionMode
    @AppStorage private var sound: BackgroundSound
    @State private var preview = SoundPreview()
    @State private var listening = false

    init(mode: SessionMode) {
        self.mode = mode
        _sound = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
    }

    var body: some View {
        PaletteForm {
            Section {
                choice(.off)
            }
            Section("Noise") {
                ForEach(BackgroundSound.Kind.noises) { choice($0) }
            }
            Section("Singing bowls") {
                ForEach(BackgroundSound.Kind.bowls) { choice($0) }
            }
            Section {
                ForEach(BackgroundSound.Kind.tones) { choice($0) }
            } header: {
                Text("Tones").sectionTitle()
            }
            Section {
                // On the rows, not the section: a section's `disabled` doesn't reach its rows.
                Group {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $sound.volume, in: 0.05...1)
                            .accessibilityLabel("Background sound volume")
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                    .changedMark(sound.kind != .off && sound.volume != BackgroundSound.defaultVolume)
                    Picker(selection: $sound.fadeAfter) {
                        Text("The whole sit").tag(Int?.none)
                        ForEach(BackgroundSound.fadeChoices, id: \.self) { minutes in
                            Text("The first \(minutes) min").tag(Int?.some(minutes))
                        }
                    } label: {
                        Label("Plays for", systemImage: "timer")
                    }
                    .changedMark(sound.kind != .off && sound.fadeAfter != nil)
                    .accessibilityHint("Lets the sound fall silent partway through, so the rest of the sit is quiet.")
                    Button {
                        listening.toggle()
                    } label: {
                        // A form draws a label button's title in primary and its icon in the
                        // tint, enabled or not, so dim both by hand while there's nothing to hear.
                        Label {
                            Text(listening ? "Stop listening" : "Listen")
                                .foregroundStyle(sound.kind == .off ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                        } icon: {
                            Image(systemName: listening ? "stop.fill" : "play.fill")
                                .foregroundStyle(sound.kind == .off ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
                        }
                    }
                }
                .disabled(sound.kind == .off)
            } header: {
                Text("Volume")
            } footer: {
                Text(soundFooter)
            }
        }
        .navigationTitle("Background sound")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: listening) { _, on in on ? preview.play(sound) : preview.stop() }
        .onChange(of: sound) { _, sound in
            if sound.kind == .off { listening = false } else { preview.update(sound) }
        }
        .onDisappear {
            listening = false
            preview.stopAll()
        }
    }

    private var soundFooter: String {
        var parts = [String(localized: "Tap a sound to hear it, and tap it again to stop.", comment: "Practice settings, Background sound: the footer, its first sentence")]
        if let minutes = sound.fadeAfter {
            parts.append(String(localized: "In a sit, it starts with the sit, swelling in over a few seconds.", comment: "Practice settings, Background sound: the footer, when the sound stops partway through the sit"))
            parts.append(sound.kind.isBowl && sound.kind != .bowlSung
                ? String(localized: "After \(minutes) minutes the bowl isn't struck again and rings out to silence, so you can settle with it and go on in quiet.", comment: "Practice settings, Background sound: the footer, a struck bowl that stops after some minutes (always more than one)")
                : String(localized: "After \(minutes) minutes it fades slowly away, so you can settle with it and go on in quiet.", comment: "Practice settings, Background sound: the footer, a sound that fades after some minutes (always more than one)"))
            parts.append(String(localized: "A shorter sit ends before then, with the sound fading under the closing bell.", comment: "Practice settings, Background sound: the footer, when the sound stops partway through the sit"))
        } else {
            parts.append(String(localized: "In a sit, it starts with the sit, swelling in over a few seconds, and fades away under the closing bell, or plays on if you keep sitting.", comment: "Practice settings, Background sound: the footer, when the sound plays for the whole sit"))
        }
        parts.append(String(localized: "It fades out and back in around a pause.", comment: "Practice settings, Background sound: the footer, its last sentence"))
        return parts.joined(separator: " ")
    }

    /// Like choosing a ringtone: tapping a sound chooses it and plays it, and tapping the one
    /// playing stops it. Off chooses silence and stops whatever was playing.
    private func choice(_ kind: BackgroundSound.Kind) -> some View {
        let playing = listening && sound.kind == kind && kind != .off
        return Button {
            if kind == .off {
                sound.kind = .off
            } else if sound.kind == kind {
                listening.toggle()
            } else {
                sound.kind = kind
                listening = true
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title)
                        .foregroundStyle(.primary)
                    if let detail = kind.detail {
                        Text(detail)
                            .font(.sans(.footnote))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if playing {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(.tint)
                        .symbolEffect(.variableColor.iterative, isActive: playing)
                        .accessibilityHidden(true)
                }
                if sound.kind == kind {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(sound.kind == kind && kind != .off)
        .accessibilityAddTraits(sound.kind == kind ? .isSelected : [])
        .accessibilityValue(playing ? "Playing" : "")
        .accessibilityHint(kind == .off ? "Chooses no background sound."
                           : playing ? "Stops playing this sound."
                           : "Chooses this background sound and plays it.")
    }
}

#Preview {
    NavigationStack { BackgroundSoundView(mode: .natural) }
}
