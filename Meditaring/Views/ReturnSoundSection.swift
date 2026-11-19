import SwiftUI

/// The sound a return makes, for every practice. Tapping one chooses it and plays it, so it can
/// be chosen by ear, and tapping it again plays it again.
struct ReturnSoundSection: View {
    @AppStorage(ReturnSound.storageKey) private var storedReturnSound = ReturnSound.standard
    /// The sound chosen, as this device plays it.
    private var returnSound: ReturnSound { ReturnSound.playable(storedReturnSound) }
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    /// Haptics only, where the device has haptics to carry it.
    private var hapticsOnly: Bool { storedHapticsOnly && Hardware.hasHaptics }
    @State private var preview = SoundPreview()
    @State private var haptics: SessionHaptics?

    var body: some View {
        Section {
            ForEach(ReturnSound.available()) { choice($0) }
        } header: {
            Text("Return sound").sectionTitle()
        } footer: {
            Text(footer)
        }
        .onDisappear {
            preview.stopAll()
            haptics?.stop()
            haptics = nil
        }
    }

    private var footer: String {
        var text = String(localized: "What you hear each time you tap to come back, in every practice. Tap one to hear it. The longer ones ring out slowly: letting your attention follow the sound until it fades to silence is a gentle way back to the breath or the focus. Returns close together ring over each other.", comment: "Settings, Return sound: the footer")
        if returnSound == .vibration {
            text += " " + String(localized: "Vibration makes no sound, in any sit. Haptics need the screen on, so a return pressed from headphones with the phone locked may not be felt.", comment: "Settings, Return sound: the footer, with Vibration chosen; follows its first sentences")
        } else if hapticsOnly {
            text += " " + String(localized: "Haptics only is on, so sits feel a tap instead.", comment: "Settings, Return sound: the footer, when sits are set to Haptics only; follows its first sentences")
        }
        return text
    }

    private func choice(_ sound: ReturnSound) -> some View {
        Button {
            storedReturnSound = sound
            if sound.isHeard {
                preview.playOnce { sound.samples(sampleRate: $0) }
            } else {
                feel()
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(sound.title)
                        .foregroundStyle(.primary)
                    Text(sound.detail)
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if returnSound == sound {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(returnSound == sound && sound != .standard)
        .accessibilityAddTraits(returnSound == sound ? .isSelected : [])
        .accessibilityHint(sound.isHeard ? "Chooses this return sound and plays it." : "Chooses a vibration with no sound and plays it.")
    }

    private func feel() {
        preview.stopAll()
        if haptics == nil {
            let haptics = SessionHaptics()
            haptics.start()
            self.haptics = haptics
        }
        haptics?.returnedFading()
    }
}

#Preview {
    PaletteForm { ReturnSoundSection() }
}
