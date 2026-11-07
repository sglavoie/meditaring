import AVFoundation
import Testing
@testable import Meditaring

struct CueVoiceTests {
    private func render(audible: Bool, frames: Int = 48_000 * 8) -> (peak: Float, elapsed: Double) {
        let plan = SessionPlan(minutes: 1, pattern: .cyclicSigh())
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: plan, clock: clock, audible: audible)
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        clock.chimeRequests.add(1, ordering: .relaxed)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames)
        return (samples.map(abs).max() ?? 0, clock.elapsed)
    }

    @Test func soundedSitMakesSound() {
        let result = render(audible: true)
        #expect(result.peak > 0.01)
        #expect(result.elapsed == 8)
    }

    @Test func hapticsOnlySitIsSilentButKeepsTime() {
        let result = render(audible: false)
        #expect(result.peak == 0)
        #expect(result.elapsed == 8)
    }

    /// With no cues and the background sound off, nothing plays between the start and the bell.
    @Test func naturalSitWithoutBackgroundIsSilentUntilTheBell() {
        let plan = SessionPlan(minutes: 1, pattern: nil)
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .off))
        let frames = 48_000 * 30
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames)
        #expect(samples.map(abs).max() == 0)
        #expect(clock.elapsed == 30)
    }

    /// The recorded reminder plays once, at its moment, and nothing else plays around it.
    @Test func reminderPlaysAtItsMomentOnly() {
        let rate = 1_000.0
        let plan = SessionPlan(minutes: 1, pattern: nil, leadIn: 0, reminder: true)
        let clock = AudioClock(sampleRate: rate)
        let clip = [Float](repeating: 0.5, count: 500)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .off),
                             reminder: clip, reminderLevel: 0.6)
        let frames = 50_000
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        let samples = Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
        let start = Int(plan.reminderAt! * rate)
        #expect(start == 30_000)
        #expect(samples[..<start].allSatisfy { $0 == 0 })
        #expect(samples[start..<(start + 500)].allSatisfy { abs($0 - 0.3) < 1e-6 })
        #expect(samples[(start + 500)...].allSatisfy { $0 == 0 })
    }
}
