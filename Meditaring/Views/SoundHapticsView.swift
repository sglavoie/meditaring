import SwiftUI

/// How sits carry their cues, and the sound a return makes.
struct SoundHapticsView: View {
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SitCues.soundOnlyKey) private var soundOnly = false
    @AppStorage(ReturnSound.storageKey) private var returnSound = ReturnSound.standard

    /// The three ways a sit can carry its cues, kept as two switches that are never both on.
    private var cues: Binding<SitCues> {
        Binding {
            SitCues(hapticsOnly: hapticsOnly, soundOnly: soundOnly)
        } set: {
            hapticsOnly = $0.isHapticsOnly
            soundOnly = $0.isSoundOnly
        }
    }

    var body: some View {
        PaletteForm {
            Section {
                Picker(selection: cues) {
                    ForEach(SitCues.allCases) { Text($0.title).tag($0) }
                } label: {
                    Label("Sits play", systemImage: "iphone.radiowaves.left.and.right")
                }
                .changedMark(hapticsOnly || soundOnly)
            } footer: {
                Text("Sound and haptics plays each sit aloud and taps the breath under it. Sound only leaves those taps out, and the ones for pausing and carrying on, so nothing is felt but a Vibration return. Haptics only makes every sit silent: no tones, chime or bell. The phone taps the breath, each return, and three firm taps when the time is up. Haptics need the screen on, so keep the phone unlocked during a sit.")
            }
            Section {
                NavigationLink {
                    returnSoundPage
                } label: {
                    LabeledContent {
                        Text(returnSound.title)
                    } label: {
                        Label("Return sound", systemImage: "speaker.wave.2")
                    }
                }
                .changedMark(returnSound != .standard)
            } footer: {
                Text("What you hear each time you tap to come back, in every practice.")
            }
        }
        .navigationTitle("Sound & haptics")
        .navigationBarTitleDisplayMode(.inline)
        .debugSettingsPage(depth: 1) { $0 == "returnSound" ? AnyView(returnSoundPage) : nil }
    }

    private var returnSoundPage: some View { ReturnSoundPage() }
}

/// The return sounds on a page of their own: under Sound & haptics, or straight from Settings on a
/// device with no haptics, where it's all that page would hold.
struct ReturnSoundPage: View {
    var body: some View {
        PaletteForm { ReturnSoundSection() }
            .navigationTitle("Return sound")
            .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { SoundHapticsView() }
}
