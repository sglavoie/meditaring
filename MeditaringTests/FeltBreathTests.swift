import AVFoundation
import Testing
@testable import Meditaring

/// A breath cue of Haptics: the breath is felt, not heard, and the rest of the sit sounds as before.
struct FeltBreathTests {
    private func peak(breathHeard: Bool, chime: Bool = false, seconds: Int = 20) -> Float {
        let rate = 8_000.0
        let plan = SessionPlan(minutes: 1, pattern: .cyclicSigh(), leadIn: 0)
        let clock = AudioClock(sampleRate: rate)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .off),
                             breathHeard: breathHeard)
        let frames = Int(rate) * seconds
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        if chime { clock.chimeRequests.add(1, ordering: .relaxed) }
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames).map(abs).max() ?? 0
    }

    @Test func heardBreathSounds() {
        #expect(peak(breathHeard: true) > 0.01)
    }

    @Test func feltBreathMakesNoSound() {
        #expect(peak(breathHeard: false) == 0)
    }

    @Test func feltBreathStillRingsReturns() {
        #expect(peak(breathHeard: false, chime: true) > 0.01)
    }

    @Test func onlyHapticsIsUnheard() {
        #expect(BreathSound.tones.isHeard)
        #expect(BreathSound.human.isHeard)
        #expect(!BreathSound.haptics.isHeard)
    }

    /// An iPad or a Mac has nothing to feel a breath with: Haptics isn't offered, and one synced
    /// from an iPhone breathes with the tones instead of in silence.
    @Test func noHapticsMeansAHeardBreath() {
        #expect(BreathSound.offered(recordings: true, haptics: false) == [.tones, .human])
        #expect(BreathSound.playable(.haptics, haptics: false) == .tones)
        #expect(BreathSound.playable(.human, haptics: false) == .human)
        #expect(BreathSound.playable(.haptics, haptics: true) == .haptics)
    }

    @Test func hapticsIsOfferedWithoutRecordings() {
        #expect(BreathSound.offered(recordings: false) == [.tones, .haptics])
        #expect(BreathSound.offered(recordings: true) == [.tones, .human, .haptics])
    }

    @Test func savedChoiceRoundTrips() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        #expect(BreathSound.saved(.box, defaults: defaults) == .tones)
        defaults.set(BreathSound.haptics.rawValue, forKey: BreathSound.storageKey(.box))
        #expect(BreathSound.saved(.box, defaults: defaults) == .haptics)
        #expect(BreathSound.saved(.cyclicSigh, defaults: defaults) == .tones)
    }

    @Test func everyBreathStepIsTappedAndNothingElse() {
        for phase in [BreathPhase.inhale, .topUp, .holdIn, .exhale, .holdOut] {
            #expect(phase.isBreathStep)
            #expect(!SessionHaptics.taps(phase).isEmpty)
        }
        for phase in [BreathPhase.settling, .open, .focus, .closing, .overtime, .finished] {
            #expect(!phase.isBreathStep)
        }
    }
}
