import AVFoundation
import Foundation
import Testing
@testable import Meditaring

struct ReturnSoundTests {
    static let heard = ReturnSound.allCases.filter(\.isHeard)

    @Test(arguments: heard)
    func eachSoundRingsUnderTheClosingBellAndEndsInSilence(sound: ReturnSound) {
        let samples = sound.samples(sampleRate: 48_000)
        #expect(samples.count == Int(sound.seconds * 48_000))
        let peak = samples.map(abs).max() ?? 0
        // Clearly heard, but under the closing bell, which peaks near 0.16.
        #expect(peak > 0.03)
        #expect(peak <= 0.12)
        // No click at either end.
        #expect(abs(samples[0]) < 0.001)
        #expect(samples.suffix(48).map(abs).max() ?? 1 < 0.001)
    }

    /// Matched by how loud they sound over their first second, so changing the sound never
    /// makes a return startle or vanish under a background sound.
    @Test(arguments: heard)
    func everySoundIsAboutAsPresentAsTheChime(sound: ReturnSound) {
        func level(_ sound: ReturnSound) -> Double {
            let start = sound.samples(sampleRate: 48_000).prefix(48_000)
            return sqrt(start.reduce(0) { $0 + Double($1 * $1) } / Double(start.count))
        }
        let ratio = level(sound) / level(.chime)
        #expect(ratio > 0.8)
        #expect(ratio < 1.3)
    }

    @Test func sitsKeepTheChimeTheyRangBeforeThereWasAChoice() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        #expect(ReturnSound.saved(defaults: defaults) == .chime)
        defaults.set(ReturnSound.tingsha.rawValue, forKey: ReturnSound.storageKey)
        #expect(ReturnSound.saved(defaults: defaults) == .tingsha)
        defaults.set("cowbell", forKey: ReturnSound.storageKey)
        #expect(ReturnSound.saved(defaults: defaults) == .chime)
    }

    /// With no haptics, Vibration isn't offered, and one synced from an iPhone rings the chime.
    @Test func noHapticsMeansAHeardReturn() {
        #expect(!ReturnSound.available(haptics: false).contains(.vibration))
        #expect(ReturnSound.available(haptics: true) == ReturnSound.allCases)
        #expect(ReturnSound.playable(.vibration, haptics: false) == .standard)
        #expect(ReturnSound.playable(.tingsha, haptics: false) == .tingsha)
        #expect(ReturnSound.playable(.vibration, haptics: true) == .vibration)
    }

    /// The chime is still the one every return rang before: A5 and E6, struck and gone in 1.5 s.
    @Test func theChimeSoundsAsItAlwaysDid() {
        let samples = ReturnSound.chime.samples(sampleRate: 48_000)
        for i in stride(from: 0, to: Int(1.4 * 48_000), by: 997) {
            let dt = Double(i) / 48_000
            let old = 0.08 * exp(-dt * 3.5) * min(1, dt * 200) * (sin(2 * .pi * 880 * dt) + 0.5 * sin(2 * .pi * 1320 * dt))
            #expect(abs(Double(samples[i]) - old) < 1e-6)
        }
    }

    private func render(_ voice: CueVoice, frames: Int) -> [Float] {
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }

    /// An unpaced sit with no focuses: past its lead-in, a return is all that sounds.
    private func quietPlan() -> SessionPlan {
        SessionPlan(minutes: 3, pattern: nil)
    }

    /// The chosen sound is what rings at a return, sample for sample.
    @Test func aReturnRingsTheChosenSound() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .crystalBowl)
        // Well past the lead-in, where nothing else sounds.
        _ = render(voice, frames: 48_000 * 20)
        clock.chimeRequests.add(1, ordering: .relaxed)
        let rendered = render(voice, frames: 48_000)
        let expected = Array(ReturnSound.crystalBowl.samples(sampleRate: 48_000).prefix(48_000))
        let worst = zip(rendered, expected).map { abs($0 - $1) }.max() ?? 1
        #expect(worst < 1e-6)
    }

    /// A second return lets the first ring on beneath it instead of cutting it off.
    @Test func returnsCloseTogetherRingOverEachOther() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .tingsha)
        _ = render(voice, frames: 48_000 * 20)
        clock.chimeRequests.add(1, ordering: .relaxed)
        _ = render(voice, frames: 24_000)
        clock.chimeRequests.add(1, ordering: .relaxed)
        let rendered = render(voice, frames: 4_800)
        let tingsha = ReturnSound.tingsha.samples(sampleRate: 48_000)
        let worst = (0..<4_800).map { abs(Double(rendered[$0]) - Double(tingsha[$0] + tingsha[24_000 + $0])) }.max() ?? 1
        #expect(worst < 1e-6)
    }

    /// Vibration is felt, never heard: it gives the sit's audio nothing to play.
    @Test func vibrationIsOnlyFelt() {
        #expect(!ReturnSound.vibration.isHeard)
        #expect(ReturnSound.vibration.samples(sampleRate: 48_000).isEmpty)
        #expect(ReturnSound.allCases.filter { !$0.isHeard } == [.vibration])
    }

    /// A silent sit makes no sound at a return; the haptics carry it.
    @Test func aSilentSitRingsNothing() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .bowl, audible: false)
        _ = render(voice, frames: 48_000 * 20)
        clock.chimeRequests.add(1, ordering: .relaxed)
        #expect(render(voice, frames: 48_000).allSatisfy { $0 == 0 })
    }

    /// Taking a return back plays the undo sound, sample for sample, over whatever else rings.
    @Test func anUndoPlaysTheTwoFallingNotes() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .chime)
        _ = render(voice, frames: 48_000 * 20)
        clock.undoRequests.add(1, ordering: .relaxed)
        let rendered = render(voice, frames: 48_000)
        let undo = UndoSound.samples(sampleRate: 48_000)
        let worst = (0..<undo.count).map { abs(rendered[$0] - undo[$0]) }.max() ?? 1
        #expect(worst < 1e-6)
        // Once, then silence.
        #expect(rendered[undo.count...].allSatisfy { $0 == 0 })
    }

    /// The undo is quieter and shorter than any return, falls from E to C, and ends without a click.
    @Test func theUndoSoundIsSoftShortAndFalling() {
        let undo = UndoSound.samples(sampleRate: 48_000)
        let loudest = undo.map(abs).max() ?? 0
        for sound in ReturnSound.allCases where sound.isHeard {
            #expect(loudest < sound.samples(sampleRate: 48_000).map(abs).max() ?? 0)
            #expect(UndoSound.seconds < sound.seconds)
        }
        #expect(UndoSound.notes == [659.25, 523.25])
        #expect(abs(undo.last ?? 1) < 1e-4)
    }

    /// A return taken back stops ringing within a moment instead of ringing on for its full length.
    @Test func anUndoStopsTheReturnsRing() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .crystalBowl)
        _ = render(voice, frames: 48_000 * 20)
        clock.chimeRequests.add(1, ordering: .relaxed)
        _ = render(voice, frames: 24_000)
        clock.cutRequests.add(1, ordering: .relaxed)
        clock.undoRequests.add(1, ordering: .relaxed)
        // Past the cut's fade and the undo sound, nothing is left.
        _ = render(voice, frames: Int(48_000 * max(CueVoice.cutSeconds, UndoSound.seconds)) + 10)
        #expect(render(voice, frames: 48_000).allSatisfy { $0 == 0 })
    }

    /// Only the newest ring stops: an earlier return, still ringing, rings on.
    @Test func anUndoLeavesEarlierReturnsRinging() {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                             returnSound: .tingsha)
        _ = render(voice, frames: 48_000 * 20)
        clock.chimeRequests.add(1, ordering: .relaxed)
        _ = render(voice, frames: 24_000)
        clock.chimeRequests.add(1, ordering: .relaxed)
        _ = render(voice, frames: 24_000)
        clock.cutRequests.add(1, ordering: .relaxed)
        _ = render(voice, frames: 24_000)
        let rendered = render(voice, frames: 4_800)
        let tingsha = ReturnSound.tingsha.samples(sampleRate: 48_000)
        let worst = (0..<4_800).map { abs(Double(rendered[$0]) - Double(tingsha[72_000 + $0])) }.max() ?? 1
        #expect(worst < 1e-6)
    }

    /// With Vibration as the return sound, or a silent sit, an undo is felt, never heard.
    @Test func anUndoIsSilentWhenReturnsAreFelt() {
        for (sound, audible) in [(ReturnSound.vibration, true), (.bowl, false)] {
            let clock = AudioClock(sampleRate: 48_000)
            let voice = CueVoice(plan: quietPlan(), clock: clock, background: BackgroundSound(kind: .off),
                                 returnSound: sound, audible: audible)
            _ = render(voice, frames: 48_000 * 20)
            clock.undoRequests.add(1, ordering: .relaxed)
            #expect(render(voice, frames: 48_000).allSatisfy { $0 == 0 })
        }
    }

    /// An undo reaches the meditator the way a return would: heard, or felt when the sit is
    /// silent or face down, and always felt with Vibration.
    @Test func anUndoIsFeltWhereAReturnWouldBe() {
        #expect(ReturnCue(returnHeard: true, silenced: false) == .heard)
        #expect(ReturnCue(returnHeard: true, silenced: true) == .felt)
        #expect(ReturnCue(returnHeard: false, silenced: false) == .fading)
        #expect(ReturnCue(returnHeard: false, silenced: true) == .fading)
    }

    /// The undo's taps can't be taken for a return's or for the phone being laid face down: two
    /// taps, the second fainter, both lighter than a return's.
    @Test func theUndoIsFeltAsItsOwnTaps() {
        let taps = SessionHaptics.undoneTaps
        #expect(taps.count == 2)
        #expect(taps[1].1 < taps[0].1)
        #expect(taps.allSatisfy { $0.1 < 1 })
    }
}
