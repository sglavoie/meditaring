import AVFoundation
import CoreAudio
import Synchronization

/// Plays a background sound on its own, so it can be heard while it's being chosen.
/// Changing the sound fades the old one out and the new one in; volume changes glide.
/// It also rings a minute bell once, over the sound or on its own.
@MainActor
final class SoundPreview {
    private let engine = AVAudioEngine()
    private let state = PreviewState()
    /// Set once the engine is wired up, at the rate everything is rendered for.
    private var sampleRate: Double?
    private var stopTask: Task<Void, Never>?
    /// Whether the background sound is playing. A bell may ring with it off.
    private(set) var isPlaying = false
    /// Each bell is rendered the first time it's rung, then kept for the life of the preview.
    private var bells: [MinuteBell: [Float]] = [:]
    /// When the bell last rung has faded.
    private var bellEnds = ContinuousClock.now

    func play(_ sound: BackgroundSound) {
        update(sound)
        state.playing.store(true, ordering: .relaxed)
        isPlaying = true
        if start() == nil { isPlaying = false }
    }

    /// Rings `bell` once from its strike, cutting off one already ringing.
    func ring(_ bell: MinuteBell) {
        guard let rate = start() else { return }
        let samples = bells[bell] ?? bell.samples(sampleRate: rate)
        bells[bell] = samples
        state.bell.withLock { slot in
            // The render thread swaps the old bell back in here, so it's freed on this thread, not that one.
            slot.samples = samples
            slot.fresh = true
        }
        bellEnds = .now + .seconds(bell.seconds)
        if !isPlaying { release() }
    }

    /// Plays a short sound once, made at the engine's rate, in the bell's place.
    /// Returns how long it lasts, or nil if it can't play.
    @discardableResult
    func playOnce(_ make: (Double) -> [Float]) -> Duration? {
        guard let rate = start() else { return nil }
        let samples = make(rate)
        state.bell.withLock { slot in
            slot.samples = samples
            slot.fresh = true
        }
        let length = Duration.seconds(Double(samples.count) / rate)
        bellEnds = .now + length
        if !isPlaying { release() }
        return length
    }

    /// Starts the engine if needed, returning its sample rate, or nil if it can't play.
    private func start() -> Double? {
        stopTask?.cancel()
        stopTask = nil
        if engine.isRunning, let sampleRate { return sampleRate }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            if sampleRate == nil {
                let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
                guard let format = AVAudioFormat(standardFormatWithSampleRate: rate > 0 ? rate : 48_000,
                                                 channels: 1) else { return nil }
                let node = Self.makeSourceNode(format: format, voice: PreviewVoice(state: state,
                                                                                    sampleRate: format.sampleRate))
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: format)
                sampleRate = format.sampleRate
            }
            engine.prepare()
            try engine.start()
            return sampleRate
        } catch {
            return nil
        }
    }

    /// Takes effect at once while playing, with a short crossfade.
    func update(_ sound: BackgroundSound) {
        state.kind.store(BackgroundSound.Kind.allCases.firstIndex(of: sound.kind) ?? 0, ordering: .relaxed)
        state.amplitude.store(Int(sound.amplitude * PreviewState.scale), ordering: .relaxed)
    }

    /// Fades the background sound out, lets a ringing bell finish, then releases the audio
    /// so other apps can play again.
    func stop() {
        guard isPlaying else { return }
        isPlaying = false
        state.playing.store(false, ordering: .relaxed)
        release()
    }

    /// Stops a bell that's ringing too, right away, with only the short fade: for leaving the screen.
    func stopAll() {
        state.bell.withLock { slot in
            slot.samples = []
            slot.fresh = true
        }
        bellEnds = .now
        if isPlaying { stop() } else if engine.isRunning { release() }
    }

    private func release() {
        stopTask?.cancel()
        let until = max(bellEnds, .now + .seconds(PreviewVoice.fadeSeconds + 0.1))
        stopTask = Task { [engine] in
            try? await Task.sleep(until: until)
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
    /// A bell to ring, handed over whole. The render thread only tries the lock, so it never waits.
    let bell = Mutex(BellSlot())
}

struct BellSlot: Sendable {
    var samples: [Float] = []
    /// Set when `samples` is a new bell to ring; cleared once the render thread has taken it.
    var fresh = false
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
    private var bell: [Float] = []
    private var bellIndex = 0
    /// Where a bell cut off by another left off, sliding quickly to zero so the cut doesn't click.
    private var bellTail = 0.0
    private let tailStep: Double

    init(state: PreviewState, sampleRate: Double) {
        self.state = state
        self.sampleRate = sampleRate
        generator = NoiseGenerator(kind: .off, sampleRate: sampleRate)
        step = 1 / (Self.fadeSeconds * sampleRate)
        tailStep = exp(-1 / (0.005 * sampleRate))
    }

    func render(frameCount: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        let kinds = BackgroundSound.Kind.allCases
        let wanted = kinds[min(kinds.count - 1, max(0, state.kind.load(ordering: .relaxed)))]
        let target = Double(state.amplitude.load(ordering: .relaxed)) / PreviewState.scale
        let playing = state.playing.load(ordering: .relaxed)
        // Glide toward the volume over a block, so dragging the slider never crackles.
        let glide = 1 - exp(-Double(frameCount) / (0.05 * sampleRate))
        state.bell.withLockIfAvailable { slot in
            guard slot.fresh else { return }
            bellTail = bellIndex < bell.count ? Double(bell[bellIndex]) : 0
            // Swapped, not assigned, so the old bell is freed on the main thread, not this one.
            swap(&slot.samples, &bell)
            slot.fresh = false
            bellIndex = 0
        }
        for i in 0..<frameCount {
            // A different sound fades the current one out first, then swaps.
            let switching = wanted != generator.kind
            if switching && level == 0 { generator = NoiseGenerator(kind: wanted, sampleRate: sampleRate) }
            level = playing && !switching ? min(1, level + step) : max(0, level - step)
            let eased = level * level * (3 - 2 * level)
            var sample = level > 0 ? amplitude * eased * generator.next() : 0
            if bellIndex < bell.count {
                sample += Double(bell[bellIndex])
                bellIndex += 1
            }
            sample += bellTail
            bellTail *= tailStep
            for buffer in buffers {
                buffer.mData?.assumingMemoryBound(to: Float.self)[i] = Float(max(-1, min(1, sample)))
            }
        }
        amplitude += (target - amplitude) * glide
    }
}
