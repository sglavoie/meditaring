import AVFoundation

/// Plays the meditator's music, under a sit or while it's being chosen. Its own player beside the
/// sit's engine: it reads the file as it goes, so an hour of music takes no memory, and keeps its
/// stereo, unplaced. The sit tells it when to pause, fall silent and end.
@MainActor
final class MusicPlayer: NSObject, AVAudioPlayerDelegate {
    /// How long it takes to fade in, at the start and after a pause. Shorter than the background
    /// sound's swell, so a recording that opens with words keeps them.
    static let fadeInSeconds = 1.0

    private let player: AVAudioPlayer
    private var level: Float
    private var muted = false
    private var paused = false
    /// Played once to its end. Playing again would start it over.
    private var ended = false
    private var pausing: Task<Void, Never>?
    /// Called when music that plays once reaches its end.
    var onEnd: (() -> Void)?

    var isPlaying: Bool { player.isPlaying }

    /// Nil when there's no music, or its file is gone or can't be read: the sit goes on without it.
    init?(_ music: SitMusic, in folder: URL = MusicLibrary.folder) {
        guard let file = music.file,
              let player = try? AVAudioPlayer(contentsOf: folder.appending(path: file)) else { return nil }
        self.player = player
        level = music.level
        super.init()
        player.numberOfLoops = music.loops ? -1 : 0
        player.delegate = self
    }

    func play() {
        guard !ended else { return }
        if !player.isPlaying {
            player.volume = 0
            player.play()
            DebugSoundtrack.played(player, volume: level)
        }
        fade(to: muted ? 0 : level, over: Self.fadeInSeconds)
    }

    /// Takes a new volume and repeat while it plays.
    func update(_ music: SitMusic) {
        level = music.level
        player.numberOfLoops = music.loops ? -1 : 0
        fade(to: level, over: 0.05)
    }

    func setPaused(_ paused: Bool) {
        self.paused = paused
        pausing?.cancel()
        guard paused else { return play() }
        fade(to: 0, over: CueVoice.fadeSeconds)
        pausing = Task { [player] in
            try? await Task.sleep(for: .seconds(CueVoice.fadeSeconds))
            if !Task.isCancelled { player.pause() }
        }
    }

    /// Fades to silence, or back, while it plays on underneath.
    func setMuted(_ muted: Bool) {
        self.muted = muted
        if !paused { fade(to: muted ? 0 : level, over: CueVoice.muteFadeSeconds) }
    }

    func fadeOut(over seconds: Double) { fade(to: 0, over: seconds) }

    func stop() {
        pausing?.cancel()
        player.stop()
    }

    private func fade(to volume: Float, over seconds: Double) {
        player.setVolume(DebugAudio.level(volume), fadeDuration: seconds)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            ended = true
            onEnd?()
        }
    }
}
