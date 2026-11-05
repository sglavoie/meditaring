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
}
