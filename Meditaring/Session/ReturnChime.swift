import AVFoundation

/// The summary plays a sit's returns back as music: as the new ring reaches each one, a soft
/// bell note sounds, each a step higher on a pentatonic scale, so the moments of noticing become
/// a short tune of the sit's own. A pentatonic scale has no clashing steps, so notes ringing over
/// each other always sound settled.
@MainActor
final class ReturnChime {
    /// The major pentatonic from G4, climbing two octaves.
    nonisolated static let scale: [Double] = [392.00, 440.00, 493.88, 587.33, 659.25,
                                              783.99, 880.00, 987.77, 1174.66, 1318.51]
    private var players: [AVAudioPlayer] = []
    private var rendering: Task<Void, Never>?

    /// Renders the notes off the main thread, ready for the ring to start growing.
    func prepare() {
        guard rendering == nil else { return }
        rendering = Task {
            let notes = await Task.detached(priority: .userInitiated) {
                Self.scale.map { Self.note(frequency: $0) }
            }.value
            players = notes.compactMap { data in
                let player = try? AVAudioPlayer(data: data)
                player?.volume = 0.32
                player?.prepareToPlay()
                return player
            }
        }
    }

    /// The `index`th return (from 1), a step higher than the one before. Past the top of the
    /// scale the tune turns back down, so a sit with many returns still sounds like one tune.
    func play(_ index: Int) {
        guard index > 0, !players.isEmpty else { return }
        let span = players.count - 1
        let cycle = (index - 1) % (2 * span)
        let step = cycle <= span ? cycle : 2 * span - cycle
        let player = players[step]
        player.currentTime = 0
        player.play()
    }

    /// A soft struck bell: a sine with an inharmonic partial above it, a quick attack and a long
    /// fall, in a 16-bit mono WAV.
    nonisolated static func note(frequency: Double, seconds: Double = 2.2, sampleRate: Double = 44_100) -> Data {
        let count = Int(seconds * sampleRate)
        var samples = [Int16](repeating: 0, count: count)
        let step = 2 * Double.pi * frequency / sampleRate
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let phase = step * Double(i)
            let body = sin(phase) * exp(-t * 2.2)
            // The partials a small bell rings with, fading faster than its fundamental.
            let shimmer = 0.22 * sin(phase * 2.76) * exp(-t * 5.5) + 0.08 * sin(phase * 5.4) * exp(-t * 9)
            let attack = min(t / 0.006, 1)
            samples[i] = Int16(max(-1, min(1, 0.5 * (body + shimmer) * attack)) * Double(Int16.max))
        }
        return Self.wav(samples, sampleRate: Int(sampleRate))
    }

    /// Samples as a 16-bit mono WAV that AVAudioPlayer can play from memory.
    nonisolated static func wav(_ samples: [Int16], sampleRate: Int) -> Data {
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
