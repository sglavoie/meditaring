import AVFoundation
import Testing
@testable import Meditaring

struct BackgroundSoundTests {
    @Test func roundTripsThroughStorage() {
        let sound = BackgroundSound(kind: .tone250, volume: 0.7)
        #expect(BackgroundSound(rawValue: sound.rawValue) == sound)
        #expect(BackgroundSound(rawValue: "nonsense") == nil)
        #expect(BackgroundSound(rawValue: "pink@3")?.volume == 1)
    }

    @Test func offIsSilent() {
        #expect(!BackgroundSound().isOn)
        #expect(BackgroundSound(kind: .off, volume: 1).amplitude == 0)
    }

    @Test(arguments: BackgroundSound.Kind.allCases.filter { $0 != .off })
    func everySoundIsNormalized(kind: BackgroundSound.Kind) {
        var generator = NoiseGenerator(kind: kind, sampleRate: 48_000)
        let n = 48_000 * 20
        var sum = 0.0
        for _ in 0..<n { let s = generator.next(); sum += s * s }
        let rms = (sum / Double(n)).squareRoot()
        #expect(abs(rms - 1) < 0.15, "\(kind) RMS \(rms)")
    }

    /// Renders only the background, on a natural sit, and returns the RMS of each second.
    private func secondByRMS(seconds: Int, minutes: Int = 1, endAt: Int? = nil) -> [Double] {
        let rate = 48_000
        let plan = SessionPlan(minutes: minutes, pattern: nil)
        let clock = AudioClock(sampleRate: Double(rate))
        let quietClock = AudioClock(sampleRate: Double(rate))
        let quiet = CueVoice(plan: plan, clock: quietClock)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .white, volume: 1))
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

    @Test func fadesOutWhenEndedEarly() {
        let rms = secondByRMS(seconds: 13, endAt: 10)
        #expect(rms[10] > 0.01)
        #expect(rms[11] < rms[10])
        #expect(rms[12] == 0)
    }
}
