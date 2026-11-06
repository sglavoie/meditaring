import AVFoundation
import Foundation
import Testing
@testable import Meditaring

struct MinuteBellSoundTests {
    @Test(arguments: MinuteBell.allCases)
    func eachBellRingsSoftlyAndEndsInSilence(bell: MinuteBell) {
        let samples = bell.samples(sampleRate: 48_000)
        #expect(samples.count == Int(bell.seconds * 48_000))
        let peak = samples.map(abs).max() ?? 0
        // Clearly heard, but well under the closing bell, which peaks near 0.16.
        #expect(peak > 0.02)
        #expect(peak <= 0.08)
        // No click at either end.
        #expect(abs(samples[0]) < 0.001)
        #expect(samples.suffix(48).map(abs).max() ?? 1 < 0.001)
        // Short enough to fit the gap the plan leaves before the closing bell.
        #expect(bell.seconds <= SessionPlan.minuteBellClearance)
    }

    /// Bells are matched by how loud they sound over their first two seconds, not by their peaks:
    /// a thin, high bell matched by peak alone was too faint to hear over a background sound.
    @Test(arguments: MinuteBell.allCases)
    func everyBellIsAboutAsPresentAsTheSoftBell(bell: MinuteBell) {
        func level(_ bell: MinuteBell) -> Double {
            let start = bell.samples(sampleRate: 48_000).prefix(96_000)
            return sqrt(start.reduce(0) { $0 + Double($1 * $1) } / Double(start.count))
        }
        let ratio = level(bell) / level(.softBell)
        #expect(ratio > 0.75)
        #expect(ratio < 1.4)
    }

    @Test func aPracticeKeepsTheBellItRangBeforeThereWasAChoice() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        #expect(MinuteBell.saved(.natural, defaults: defaults) == .softBell)
        defaults.set(MinuteBell.gong.rawValue, forKey: MinuteBell.storageKey(.natural))
        #expect(MinuteBell.saved(.natural, defaults: defaults) == .gong)
        #expect(MinuteBell.saved(.bodyScan, defaults: defaults) == .softBell)
        defaults.set("cowbell", forKey: MinuteBell.storageKey(.natural))
        #expect(MinuteBell.saved(.natural, defaults: defaults) == .softBell)
    }

    /// The chosen bell is what rings at the minute, sample for sample.
    @Test func theSitRingsTheChosenBell() {
        let plan = SessionPlan(minutes: 3, pattern: nil, minuteBells: true)
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: plan, clock: clock, minuteBell: .tingsha)
        let start = Int((plan.leadIn + 60) * 48_000)
        let frames = start + 48_000
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        let rendered = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0] + start, count: 48_000))
        let expected = Array(MinuteBell.tingsha.samples(sampleRate: 48_000).prefix(48_000))
        let worst = zip(rendered, expected).map { abs($0 - $1) }.max() ?? 1
        #expect(worst < 1e-6)
    }
}
