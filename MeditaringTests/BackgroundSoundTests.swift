import AVFoundation
import Testing
@testable import Meditaring

struct BackgroundSoundTests {
    @Test func roundTripsThroughStorage() {
        let sound = BackgroundSound(kind: .tone250, volume: 0.7)
        #expect(BackgroundSound(rawValue: sound.rawValue) == sound)
        #expect(BackgroundSound(rawValue: "nonsense") == nil)
        #expect(BackgroundSound(rawValue: "pink@3")?.volume == 1)
        let fading = BackgroundSound(kind: .bowl, volume: 0.4, fadeAfter: 5)
        #expect(fading.rawValue == "bowl@0.40@5")
        #expect(BackgroundSound(rawValue: fading.rawValue) == fading)
        #expect(BackgroundSound(rawValue: "bowl@0.40")?.fadeAfter == nil, "older settings play the whole sit")
        #expect(BackgroundSound(rawValue: "bowl@0.40@soon") == nil)
    }

    @Test func offIsSilent() {
        #expect(!BackgroundSound().isOn)
        #expect(BackgroundSound(kind: .off, volume: 1).amplitude == 0)
    }

    @Test(arguments: BackgroundSound.Kind.allCases.filter { $0 != .off })
    func everySoundIsNormalized(kind: BackgroundSound.Kind) {
        var generator = NoiseGenerator(kind: kind, sampleRate: 48_000, seed: 1)
        // Struck bowls come and go, so they're only steady over a few minutes, and even then
        // within about a sixth either way.
        let n = 48_000 * (kind.isBowl ? 240 : 20)
        var sum = 0.0
        for _ in 0..<n { let s = generator.next(); sum += s * s }
        let rms = (sum / Double(n)).squareRoot()
        #expect(abs(rms - 1) < (kind.isBowl ? 0.2 : 0.15), "\(kind) RMS \(rms)")
    }

    static let struckBowls: [BackgroundSound.Kind] = [.bowl, .bowlLarge, .bowlSmall, .bowlSet, .bowlMeditation]
    static let loneBowls: [BackgroundSound.Kind] = [.bowl, .bowlLarge, .bowlSmall]

    /// Each half second's peak, at full volume, over the first `seconds`.
    private func peaks(_ kind: BackgroundSound.Kind, seconds: Int, seed: UInt64 = 1,
                       firstStrike: Double = 4.5) -> [Double] {
        var generator = NoiseGenerator(kind: kind, sampleRate: 48_000, seed: seed, firstStrike: firstStrike)
        let amplitude = BackgroundSound(kind: kind, volume: 1).amplitude
        return (0..<(seconds * 2)).map { _ in
            (0..<24_000).reduce(0) { peak, _ in max(peak, abs(generator.next() * amplitude)) }
        }
    }

    @Test(arguments: [BackgroundSound.Kind.bowlSet, .bowlSung])
    func aSetOrASungBowlRingsFromTheStart(kind: BackgroundSound.Kind) {
        let peaks = peaks(kind, seconds: 4)
        #expect(peaks.allSatisfy { $0 > 0.01 }, "\(kind) is already ringing, not silent until its first strike")
    }

    @Test(arguments: loneBowls)
    func aLoneBowlIsSilentUntilItsFirstStrike(kind: BackgroundSound.Kind) {
        let peaks = peaks(kind, seconds: 6)
        #expect(peaks[..<9].allSatisfy { $0 == 0 })
        #expect(peaks[9] > 0.1)
    }

    @Test(arguments: struckBowls)
    func aStruckBowlIsFirstStruckWhenAsked(kind: BackgroundSound.Kind) {
        let peaks = peaks(kind, seconds: 6)
        #expect(peaks[9] > 2 * peaks[8], "\(kind) is struck between 4.5 and 5 s")
        let soon = self.peaks(kind, seconds: 1, firstStrike: 0.5)
        #expect(soon[1] > 2 * soon[0], "\(kind) is struck at 0.5 s, for the preview")
    }

    @Test(arguments: loneBowls)
    func aLoneBowlRingsOutToSilenceBeforeItsStruckAgain(kind: BackgroundSound.Kind) {
        let rate = 48_000
        var generator = NoiseGenerator(kind: kind, sampleRate: Double(rate), seed: 1, firstStrike: 1)
        var strikes: [Int] = []
        var silentSince = 0
        var silences: [Int] = []
        var previous = 0.0
        for i in 0..<(rate * 180) {
            let s = generator.next()
            if s == 0 && previous != 0 { silentSince = i }
            if s != 0 && previous == 0 {
                strikes.append(i)
                silences.append(i - silentSince)
            }
            previous = s
        }
        #expect(strikes.count >= 3, "\(kind) struck \(strikes.count) times")
        let ringOut = Int(kind.bowlShape!.ringOutSeconds * Double(rate))
        for (gap, silence) in zip(zip(strikes, strikes.dropFirst()).map { $1 - $0 }, silences.dropFirst()) {
            #expect(gap > ringOut, "\(kind) rings for its whole fade before the next strike")
            // Fully silent, not just faint, for at least the shortest rest.
            #expect(Double(silence) >= StruckBowls.rest.lowerBound * Double(rate) - 1)
        }
    }

    @Test(arguments: struckBowls + [.bowlSung])
    func eachSitPlaysItsOwnPattern(kind: BackgroundSound.Kind) {
        #expect(peaks(kind, seconds: 90, seed: 1) != peaks(kind, seconds: 90, seed: 2))
    }

    @Test(arguments: BackgroundSound.Kind.bowls)
    func aBowlNeverRingsFarOverTheClosingBell(kind: BackgroundSound.Kind) {
        for seed in UInt64(1)...3 {
            let loudest = peaks(kind, seconds: 120, seed: seed).max() ?? 0
            #expect(loudest < 0.4, "\(kind) peaks at \(loudest)")
        }
    }

    /// Renders only the background, on a natural sit, and returns the RMS of each second.
    private func secondByRMS(seconds: Int, minutes: Int = 1, endAt: Int? = nil,
                             sound: BackgroundSound = BackgroundSound(kind: .white, volume: 1)) -> [Double] {
        let rate = 48_000
        let plan = SessionPlan(minutes: minutes, pattern: nil)
        let clock = AudioClock(sampleRate: Double(rate))
        let quietClock = AudioClock(sampleRate: Double(rate))
        let quiet = CueVoice(plan: plan, clock: quietClock)
        let voice = CueVoice(plan: plan, clock: clock, background: sound)
        let format = AVAudioFormat(standardFormatWithSampleRate: Double(rate), channels: 1)!
        let with = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate))!
        let without = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate))!
        with.frameLength = AVAudioFrameCount(rate)
        without.frameLength = AVAudioFrameCount(rate)
        var result: [Double] = []
        for second in 0..<seconds {
            if second == endAt {
                clock.ending.store(true, ordering: .relaxed)
                quietClock.ending.store(true, ordering: .relaxed)
            }
            voice.render(frameCount: rate, into: UnsafeMutableAudioBufferListPointer(with.mutableAudioBufferList))
            quiet.render(frameCount: rate, into: UnsafeMutableAudioBufferListPointer(without.mutableAudioBufferList))
            var sum = 0.0
            for i in 0..<rate {
                let d = Double(with.floatChannelData![0][i] - without.floatChannelData![0][i])
                sum += d * d
            }
            result.append((sum / Double(rate)).squareRoot())
        }
        return result
    }

    @Test func swellsInFromTheStart() {
        let rms = secondByRMS(seconds: 6)
        #expect(rms[0] > 0, "starts right away")
        #expect(rms[0] < rms[2])
        #expect(rms[2] < rms[5])
        #expect(abs(rms[5] - BackgroundSound.Kind.white.level) < 0.02)
    }

    @Test func fadesAwayUnderTheBell() {
        let bell = Int(SessionPlan(minutes: 1, pattern: nil).totalDuration.rounded(.up))
        let rms = secondByRMS(seconds: bell + 8)
        #expect(rms[bell - 1] > 0.15)
        #expect(rms[bell + 2] < rms[bell])
        #expect(rms[bell + 7] < 0.001)
    }

    @Test func fallsSilentPartwayWhenSetTo() {
        let rms = secondByRMS(seconds: 160, minutes: 10,
                              sound: BackgroundSound(kind: .white, volume: 1, fadeAfter: 2))
        #expect(abs(rms[119] - BackgroundSound.Kind.white.level) < 0.02)
        #expect(rms[135] < rms[125])
        #expect(rms[135] > 0, "a slow fade, not a cut")
        #expect(rms[151..<160].allSatisfy { $0 == 0 }, "and silent from then on")
    }

    @Test(arguments: [BackgroundSound.Kind.bowl, .bowlSet, .bowlMeditation])
    func aStruckBowlRingsOutWhenSetToFallSilent(kind: BackgroundSound.Kind) {
        let ringOut = NoiseGenerator(kind: kind, sampleRate: 48_000).ringOutSeconds!
        let gone = 60 + Int(ringOut.rounded(.up)) + 1
        let rms = secondByRMS(seconds: gone + 5, minutes: 10,
                              sound: BackgroundSound(kind: kind, volume: 1, fadeAfter: 1))
        #expect(rms[50..<60].contains { $0 > 0 }, "rings before")
        #expect(rms[gone...].allSatisfy { $0 == 0 }, "\(kind) silent from \(gone) s")
    }

    @Test func aBowlLeftToFallSilentBeforeItsFirstStrikeIsNeverStruck() {
        var generator = NoiseGenerator(kind: .bowl, sampleRate: 48_000, seed: 1, firstStrike: 0.5)
        for _ in 0..<4_800 { _ = generator.next() }
        generator.fallSilent()
        var loudest = 0.0
        for _ in 0..<(48_000 * 60) { loudest = max(loudest, abs(generator.next())) }
        #expect(loudest == 0)
    }

    @Test func fadesOutWhenEndedEarly() {
        let rms = secondByRMS(seconds: 13, endAt: 10)
        #expect(rms[10] > 0.01)
        #expect(rms[11] < rms[10])
        #expect(rms[12] == 0)
    }
}
