import AVFoundation
import CoreHaptics

/// What holding Begin feels and sounds like: a swell under the thumb that grows as the gold
/// fills, and a soft tone rising with it, so a sit starts in the hand as well as on the glass.
/// Lifting early lets both fall away at once.
@MainActor
final class HoldFeedback {
    private var engine: CHHapticEngine?
    private var swell: CHHapticAdvancedPatternPlayer?
    private var tone: AVAudioPlayer?

    func prepare(seconds: Double) {
        if engine == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           let engine = try? CHHapticEngine() {
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = { [weak engine] in try? engine?.start() }
            self.engine = engine
        }
        if tone == nil {
            tone = try? AVAudioPlayer(data: Self.risingTone(seconds: seconds))
            tone?.volume = 0.5
            tone?.prepareToPlay()
        }
    }

    /// The thumb has come down: the swell begins, and the tone too unless the sit is to be silent.
    func began(seconds: Double, withTone: Bool) {
        prepare(seconds: seconds)
        if let engine {
            try? engine.start()
            let event = CHHapticEvent(eventType: .hapticContinuous,
                                      parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                                                   CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15)],
                                      relativeTime: 0, duration: seconds)
            let intensity = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
                .init(relativeTime: 0, value: 0.08),
                .init(relativeTime: seconds * 0.6, value: 0.35),
                .init(relativeTime: seconds, value: 0.75),
            ], relativeTime: 0)
            let sharpness = CHHapticParameterCurve(parameterID: .hapticSharpnessControl, controlPoints: [
                .init(relativeTime: 0, value: -0.1),
                .init(relativeTime: seconds, value: 0.25),
            ], relativeTime: 0)
            swell = try? engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameterCurves: [intensity, sharpness]))
            try? swell?.start(atTime: CHHapticTimeImmediate)
        }
        guard withTone, let tone else { return }
        // Quiet when the ringer is off, as a UI sound should be; a sit sets its own audio up.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        tone.stop()
        tone.currentTime = 0
        tone.volume = 0.5
        tone.play()
    }

    /// Lifted before the hold was done: everything falls away quickly.
    func cancelled() {
        try? swell?.stop(atTime: CHHapticTimeImmediate)
        swell = nil
        guard let tone, tone.isPlaying else { return }
        tone.setVolume(0, fadeDuration: 0.12)
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            if tone.volume < 0.01 { tone.stop() }
        }
    }

    /// The hold is done: the swell ends and the tone rings out on its own.
    func completed() {
        try? swell?.stop(atTime: CHHapticTimeImmediate)
        swell = nil
    }

    /// A soft tone rising a fifth over the hold, then ringing out: a sine with a little warmth
    /// above it, in a 16-bit mono WAV. Rendered once, in a few milliseconds.
    nonisolated static func risingTone(seconds: Double, sampleRate: Double = 44_100) -> Data {
        let ring = 0.9
        let count = Int((seconds + ring) * sampleRate)
        var samples = [Int16](repeating: 0, count: count)
        var phase = 0.0
        let from = 220.0, to = 330.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let rise = min(t / seconds, 1)
            // Eased glide, so it arrives at the fifth rather than overshooting into it.
            let frequency = from * pow(to / from, rise * rise * (3 - 2 * rise))
            phase += 2 * .pi * frequency / sampleRate
            let voice = sin(phase) + 0.25 * sin(2 * phase) + 0.08 * sin(3 * phase)
            let swell = t < seconds ? 0.15 + 0.85 * pow(t / seconds, 1.6) : exp(-(t - seconds) * 5)
            let attack = min(t / 0.02, 1)
            samples[i] = Int16(max(-1, min(1, 0.22 * voice * swell * attack)) * Double(Int16.max))
        }
        return wav(samples, sampleRate: Int(sampleRate))
    }

    nonisolated private static func wav(_ samples: [Int16], sampleRate: Int) -> Data {
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let bytes = samples.count * 2
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + bytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate * 2)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(bytes))
        samples.forEach { append($0) }
        return data
    }
}
