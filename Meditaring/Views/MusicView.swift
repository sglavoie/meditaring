import AVFoundation
import SwiftUI

/// A practice's music, on a page of its own: one of the files the meditator added, how loud, and
/// once or repeating. The files are shared by every practice; the choice is this one's.
struct MusicView: View {
    let mode: SessionMode
    @AppStorage private var music: SitMusic
    @State private var files = MusicLibrary.files()
    /// Set while the chosen file is being listened to.
    @State private var player: MusicPlayer?
    @State private var choosingFile = false
    @State private var adding = false
    @State private var problem: String?

    init(mode: SessionMode) {
        self.mode = mode
        _music = AppStorage(wrappedValue: SitMusic(), SitMusic.storageKey(mode))
    }

    var body: some View {
        PaletteForm {
            Section {
                choice(nil)
                ForEach(files, id: \.self) { file in
                    choice(file)
                        // A Mac with a mouse has no swipe.
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) { remove(file) }
                        }
                }
                .onDelete { offsets in offsets.map { files[$0] }.forEach(remove) }
                Button {
                    choosingFile = true
                } label: {
                    HStack {
                        Label("Add from Files\u{2026}", systemImage: "plus")
                        if adding {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(adding)
                .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.audio]) { result in
                    switch result {
                    case .success(let url): add(url)
                    case .failure(let error): problem = error.localizedDescription
                    }
                }
            } footer: {
                Text("Every practice can play the files you add. Each is copied into the app and stays on this device. Swipe one to delete the copy; your original stays where it is.")
            }
            Section {
                // On the rows, not the section: a section's `disabled` doesn't reach its rows.
                Group {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $music.volume, in: 0.05...1)
                            .accessibilityLabel("Music volume")
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                    .changedMark(music.file != nil && music.volume != SitMusic.defaultVolume)
                    Toggle(isOn: $music.loops) {
                        Label("Repeat until the sit ends", systemImage: "repeat")
                    }
                    .changedMark(music.file != nil && !music.loops)
                }
                .disabled(music.file == nil)
            } header: {
                Text("Volume")
            } footer: {
                Text(footer)
            }
        }
        .navigationTitle("Your music")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Couldn't add this file", isPresented: Binding { problem != nil } set: { if !$0 { problem = nil } },
               presenting: problem) { _ in
            Button("OK") {}
        } message: { problem in
            Text(problem)
        }
        .onChange(of: music) { _, music in player?.update(music) }
        .onDisappear(perform: stop)
    }

    private var footer: String {
        let ending = music.loops
            ? String(localized: "It starts over each time it ends, and fades away under the closing bell, or plays on if you keep sitting.", comment: "Practice settings, Your music: the footer's first sentence, when the music repeats")
            : String(localized: "It plays once. If it's shorter than the sit, the rest is quiet; if it's longer, it fades away under the closing bell, or plays on if you keep sitting.", comment: "Practice settings, Your music: the footer's first sentences, when the music plays once")
        return ending + " " + String(localized: "The bells, the voice, the breath and the background sound play over it.", comment: "Practice settings, Your music: the footer's last sentence")
    }

    /// As on the Background sound page: tapping a file chooses it and plays it, and tapping the one
    /// playing stops it.
    private func choice(_ file: String?) -> some View {
        let chosen = music.file == file
        let playing = chosen && player != nil
        return Button {
            stop()
            var picked = music
            picked.file = file
            music = picked
            if file != nil && !playing { listen(to: picked) }
        } label: {
            HStack {
                Text(file.map(SitMusic.title) ?? String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen"))
                    .foregroundStyle(.primary)
                Spacer()
                if playing {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(.tint)
                        .symbolEffect(.variableColor.iterative, isActive: playing)
                        .accessibilityHidden(true)
                }
                if chosen {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(chosen && file != nil)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityValue(playing ? "Playing" : "")
        .accessibilityHint(file == nil ? "Chooses no music."
                           : playing ? "Stops playing this music."
                           : "Chooses this music and plays it.")
    }

    private func listen(to music: SitMusic) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        player = MusicPlayer(music)
        player?.onEnd = stop
        player?.play()
    }

    private func stop() {
        guard let player else { return }
        player.stop()
        self.player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Chooses the file once it's in, but leaves it quiet: a download may finish long after the tap.
    private func add(_ url: URL) {
        adding = true
        Task {
            do {
                let file = try await MusicLibrary.add(url)
                stop()
                music.file = file
            } catch {
                problem = error.localizedDescription
            }
            files = MusicLibrary.files()
            adding = false
        }
    }

    private func remove(_ file: String) {
        if music.file == file { stop() }
        try? MusicLibrary.remove(file)
        files = MusicLibrary.files()
    }
}

#Preview {
    NavigationStack { MusicView(mode: .natural) }
}
