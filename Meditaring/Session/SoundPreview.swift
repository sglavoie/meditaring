import AVFoundation
import Synchronization

/// Plays a background sound on its own, so it can be heard while it's being chosen.
/// Changing the sound fades the old one out and the new one in; volume changes glide.
@MainActor
final class SoundPreview {
    private let engine = AVAudioEngine()
    private let state = PreviewState()
    private var attached = false
    private var stopTask: Task<Void, Never>?
    private(set) var isPlaying = false

    func play(_ sound: BackgroundSound) {
        update(sound)
        stopTask?.cancel()
        stopTask = nil
        state.playing.store(true, ordering: .relaxed)
        isPlaying = true
        guard !engine.isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            if !attached {
                let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
                guard let format = AVAudioFormat(standardFormatWithSampleRate: rate > 0 ? rate : 48_000,
                                                 channels: 1) else { return }
                let node = Self.makeSourceNode(format: format, voice: PreviewVoice(state: state,
                                                                                    sampleRate: format.sampleRate))
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
                attached = true
            }
            engine.prepare()
            try engine.start()
        } catch {
            isPlaying = false
        }
    }

    /// Takes effect at once while playing, with a short crossfade.
    func update(_ sound: BackgroundSound) {
        state.kind.store(BackgroundSound.Kind.allCases.firstIndex(of: sound.kind) ?? 0, ordering: .relaxed)
        state.amplitude.store(Int(sound.amplitude * PreviewState.scale), ordering: .relaxed)
    }

    /// Fades out, then releases the audio so other apps can play again.
    func stop() {
        guard isPlaying else { return }
        isPlaying = false
        state.playing.store(false, ordering: .relaxed)
        stopTask = Task { [engine] in
            try? await Task.sleep(for: .seconds(PreviewVoice.fadeSeconds + 0.1))
            guard !Task.isCancelled else { return }
            engine.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private nonisolated static func makeSourceNode(format: AVAudioFormat, voice: PreviewVoice) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            voice.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }
}

/// What the main actor asks of the preview. Only atomics cross to the render thread.
private final class PreviewState: Sendable {
    /// Amplitude in millionths, since atomics hold integers.
    static let scale = 1_000_000.0
    let kind = Atomic<Int>(0)
    let amplitude = Atomic<Int>(0)
    let playing = Atomic<Bool>(false)
}

/// Its mutable state is touched only by the render thread.
private final class PreviewVoice: @unchecked Sendable {
    static let fadeSeconds = 0.4
    private let state: PreviewState
    private let sampleRate: Double
    private var generator: NoiseGenerator
    private var level = 0.0
    private var amplitude = 0.0
    private let step: Double

    init(state: PreviewState, sampleRate: Double) {
        self.state = state
        self.sampleRate = sampleRate
        generator = NoiseGenerator(kind: .off, sampleRate: sampleRate)
        step = 1 / (Self.fadeSeconds * sampleRate)
    }

    func render(frameCount: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        let kinds = BackgroundSound.Kind.allCases
        let wanted = kinds[min(kinds.count - 1, max(0, state.kind.load(ordering: .relaxed)))]
        let target = Double(state.amplitude.load(ordering: .relaxed)) / PreviewState.scale
        let playing = state.playing.load(ordering: .relaxed)
        // Glide toward the volume over a block, so dragging the slider never crackles.
        let glide = 1 - exp(-Double(frameCount) / (0.05 * sampleRate))
        for i in 0..<frameCount {
            // A different sound fades the current one out first, then swaps.
            let switching = wanted != generator.kind
            if switching && level == 0 { generator = NoiseGenerator(kind: wanted, sampleRate: sampleRate) }
            level = playing && !switching ? min(1, level + step) : max(0, level - step)
            let eased = level * level * (3 - 2 * level)
            let sample = level > 0 ? amplitude * eased * generator.next() : 0
            for buffer in buffers {
                buffer.mData?.assumingMemoryBound(to: Float.self)[i] = Float(max(-1, min(1, sample)))
            }
        }
        amplitude += (target - amplitude) * glide
    }
}
