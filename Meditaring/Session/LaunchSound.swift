import AVFoundation

/// The sound of the opening ripple: a drop meeting still water, then a soft low C spreading out
/// from it as the gold ring does, its ring wavering a little as ripples do, and gone in a few
/// seconds. In the app's one key, like everything else it plays.
///
/// It plays as an ambient sound, so it stays quiet with the phone on silent, and it isn't played
/// at all over other audio, a sit that's already playing, or with Haptics only on.
@MainActor
final class LaunchSound {
    /// `@AppStorage` key for the sound as the app opens.
    nonisolated static let key = "launchSound"
    nonisolated static let defaultOn = true

    private var player: AVAudioPlayer?
    private var rendering: Task<Void, Never>?

    /// Whether the opening should make a sound at all, from the settings and what's already playing.
    static func shouldPlay(defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: key) as? Bool ?? defaultOn,
              !defaults.bool(forKey: SessionController.hapticsOnlyKey) else { return false }
        let session = AVAudioSession.sharedInstance()
        // Never over someone's music or a podcast, and never over a sit that has already taken the session.
        return !session.isOtherAudioPlaying && session.category != .playback
    }

    /// Renders the sound off the main thread, ready for the drop to land.
    func prepare() {
        guard rendering == nil else { return }
        rendering = Task {
            let data = await Task.detached(priority: .userInitiated) { Self.ripple() }.value
            player = try? AVAudioPlayer(data: data)
            player?.volume = 0.5
            player?.prepareToPlay()
        }
    }

    /// Plays it, once it's ready.
    func play() async {
        await rendering?.value
        guard let player, Self.shouldPlay() else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.currentTime = 0
        player.play()
        // The splash is gone before the ripple has rung out, and this object with it, so the player
        // is held here until it has played to silence rather than being cut off mid-ring.
        let ringOut = player.duration + 0.2
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(ringOut))
            withExtendedLifetime(player) {}
        }
    }

    /// The drop, then the ripple: a 16-bit mono WAV.
    nonisolated static func ripple(sampleRate: Double = 44_100) -> Data {
        // Long enough for the low C to decay to about -50 dB on its own before the fade below.
        let seconds = 5.6
        let count = Int(seconds * sampleRate)
        var samples = [Int16](repeating: 0, count: count)
        let tonic = ReturnChime.tonic
        var dropPhase = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            // The drop: a tiny bubble whose pitch rises quickly as it closes, from about G5 to C7,
            // over in a few hundredths of a second.
            var drop = 0.0
            if t < 0.09 {
                let glide = 1 - exp(-t / 0.022)
                let frequency = 784 + (2093 - 784) * glide
                dropPhase += 2 * .pi * frequency / sampleRate
                drop = sin(dropPhase) * exp(-t / 0.024) * min(t / 0.002, 1)
            }
            // The ripple: low C with its fifth and octave, swelling in softly just after the drop and
            // ringing out, wavering slowly as the rings spread.
            let r = t - 0.03
            var ring = 0.0
            if r > 0 {
                let phase = 2 * .pi * tonic * r
                let swell = 1 - exp(-r / 0.09)
                let waver = 1 + 0.18 * sin(2 * .pi * 3.2 * r) * exp(-r / 0.9)
                ring = swell * waver * (sin(phase) * exp(-r * 1.15)
                                        + 0.32 * sin(phase * 1.5) * exp(-r * 1.6)
                                        + 0.22 * sin(phase * 2) * exp(-r * 2.1)
                                        + 0.05 * sin(phase * 4.01) * exp(-r * 4))
            }
            // The last stretch eases to nothing on a raised cosine, starting where the ring is already
            // near silence, so the end is never heard as a cut.
            let fade = 1.6
            let tail = t < seconds - fade ? 1 : 0.5 * (1 + cos(.pi * (t - (seconds - fade)) / fade))
            let value = (0.22 * drop + 0.34 * ring) * tail
            samples[i] = Int16(max(-1, min(1, value)) * Double(Int16.max))
        }
        return ReturnChime.wav(samples, sampleRate: Int(sampleRate))
    }
}
