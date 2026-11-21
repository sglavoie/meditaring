import AVFoundation
import UIKit

/// The summary plays a sit's returns back as music: as the new ring reaches each one, a soft
/// bell note sounds, each a step higher on a pentatonic scale, so the moments of noticing become
/// a short tune of the sit's own. A pentatonic scale has no clashing steps, so notes ringing over
/// each other always sound settled.
///
/// Every sound the app makes is in C: the closing bell rings C with its fifth, a return's chime
/// is A and E, and the tunes are C major pentatonic, so a tune played while the bell rings out
/// sits inside it, and each one comes home to C as its ring closes.
@MainActor
final class ReturnChime {
    /// C major pentatonic from G4, climbing two octaves: the app's one key.
    nonisolated static let scale: [Double] = [392.00, 440.00, 523.25, 587.33, 659.25,
                                              783.99, 880.00, 1046.50, 1174.66, 1318.51]
    /// Home: C, low and soft, as a tune ends.
    nonisolated static let tonic = 261.63
    private var players: [AVAudioPlayer] = []
    private var home: AVAudioPlayer?
    private static let noteVolume: Float = 0.32
    private static let homeVolume: Float = 0.3
    private var rendering: Task<Void, Never>?
    private var tune: Task<Void, Never>?
    private let tap = UIImpactFeedbackGenerator(style: .soft)

    /// Renders the notes off the main thread, ready for the ring to start growing.
    func prepare() {
        guard rendering == nil else { return }
        rendering = Task {
            let (notes, tonic) = await Task.detached(priority: .userInitiated) {
                (Self.scale.map { Self.note(frequency: $0) }, Self.homeNote())
            }.value
            players = notes.compactMap { data in
                let player = try? AVAudioPlayer(data: data)
                player?.volume = DebugAudio.level(Self.noteVolume)
                player?.prepareToPlay()
                return player
            }
            home = try? AVAudioPlayer(data: tonic)
            home?.volume = DebugAudio.level(Self.homeVolume)
            home?.prepareToPlay()
        }
    }

    /// The tune comes home: a low C, an octave under the scale, once the ring has closed.
    func resolve() {
        guard let home else { return }
        home.currentTime = 0
        home.play()
        DebugSoundtrack.played(home, volume: Self.homeVolume)
    }

    /// Plays a ring's returns back as its tune, on demand, from where each fell round the ring:
    /// over the same time the summary took to grow it, a light tap with each note, then home.
    func playTune(_ marks: [Double]) {
        tune?.cancel()
        guard !marks.isEmpty else { return }
        // Plays as the app's other previews do, and stays quiet with the phone on silent.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        prepare()
        let seconds = Self.tuneSeconds(returns: marks.count)
        tune = Task {
            await rendering?.value
            var played = 0.0
            for (index, mark) in marks.sorted().enumerated() {
                let wait = max(0, mark * seconds - played)
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                played += wait
                play(index + 1)
                tap.impactOccurred(intensity: 0.6)
            }
            try? await Task.sleep(for: .seconds(max(0.6, seconds - played)))
            guard !Task.isCancelled else { return }
            resolve()
        }
    }

    /// Stops a tune part way, as the ring is let go.
    func stopTune() {
        tune?.cancel()
        tune = nil
    }

    /// As long as the summary takes to grow a ring with this many returns.
    nonisolated static func tuneSeconds(returns: Int) -> Double {
        min(4.5, 2.4 + 0.15 * Double(returns))
    }

    /// The low C: the tonic with its octave, struck softly and left long.
    nonisolated static func homeNote(sampleRate: Double = 44_100) -> Data {
        let seconds = 3.2
        let count = Int(seconds * sampleRate)
        var samples = [Int16](repeating: 0, count: count)
        let step = 2 * Double.pi * tonic / sampleRate
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let phase = step * Double(i)
            let body = sin(phase) * exp(-t * 1.3) + 0.45 * sin(phase * 2) * exp(-t * 1.9)
                + 0.12 * sin(phase * 3) * exp(-t * 3.5)
            let attack = min(t / 0.02, 1)
            samples[i] = Int16(max(-1, min(1, 0.42 * body * attack)) * Double(Int16.max))
        }
        return wav(samples, sampleRate: Int(sampleRate))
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
        DebugSoundtrack.played(player, volume: Self.noteVolume)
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
