import AVFoundation
import Testing
@testable import Meditaring

/// The rising bells that mark each move in Body scan and Loving-kindness, and Body scan's own
/// number of parts.
struct FocusBellsTests {
    // MARK: The setting

    @Test func bellsUnlessTheVoiceIsChosen() {
        let defaults = UserDefaults(suiteName: "focusCueTest")!
        defaults.removePersistentDomain(forName: "focusCueTest")
        #expect(FocusCue.saved(.bodyScan, defaults: defaults) == .bells)
        defaults.set(FocusCue.voice.rawValue, forKey: FocusCue.storageKey(.bodyScan))
        #expect(FocusCue.saved(.bodyScan, defaults: defaults) == .voice)
        #expect(FocusCue.saved(.lovingKindness, defaults: defaults) == .bells)
        defaults.set("nonsense", forKey: FocusCue.storageKey(.lovingKindness))
        #expect(FocusCue.saved(.lovingKindness, defaults: defaults) == .bells)
    }

    @Test func partsStayInRange() {
        let defaults = UserDefaults(suiteName: "focusPartsTest")!
        defaults.removePersistentDomain(forName: "focusPartsTest")
        #expect(FocusParts.saved(defaults: defaults) == 10)
        defaults.set(4, forKey: FocusParts.storageKey)
        #expect(FocusParts.saved(defaults: defaults) == 4)
        defaults.set(40, forKey: FocusParts.storageKey)
        #expect(FocusParts.saved(defaults: defaults) == 10)
        defaults.set(0, forKey: FocusParts.storageKey)
        #expect(FocusParts.saved(defaults: defaults) == 2)
    }

    @Test func onlyBodyScanWithBellsChoosesItsParts() {
        #expect(SessionMode.allCases.filter(\.hasSteps) == [.bodyScan, .lovingKindness])
        #expect(SessionMode.bodyScan.focusCount(cue: .bells, parts: 4) == 4)
        // The voice names its own ten, whatever number the bells were given.
        #expect(SessionMode.bodyScan.focusCount(cue: .voice, parts: 4) == 10)
        #expect(SessionMode.lovingKindness.focusCount(cue: .bells, parts: 4) == 5)
        #expect(SessionMode.openAwareness.focusCount(cue: .bells, parts: 4) == 1)
    }

    @Test func theScreenNamesTheUsualPartsOrCountsTheMeditatorsOwn() {
        #expect(SessionMode.bodyScan.focusPrompt(0, of: 10) == "feel the feet")
        #expect(SessionMode.bodyScan.focusPrompt(2, of: 5) == "part 3 of 5")
        #expect(SessionMode.bodyScan.focusPrompt(5, of: 5) == "")
        #expect(SessionMode.lovingKindness.focusPrompt(4, of: 5) == "wish all beings well")
    }

    // MARK: The bells

    @Test func theBellsRiseFromTheLowestToTheHighest() {
        for count in FocusParts.range {
            let numbers = (0..<count).map { CountBell.focusNumber(index: $0, of: count) }
            #expect(numbers.first == 1)
            #expect(numbers.last == CountBell.frequencies.count)
            // Every bell higher than the one before.
            #expect(zip(numbers, numbers.dropFirst()).allSatisfy { $0 < $1 })
        }
        // Ten parts ring the ten counts in turn; the circle of five spreads over them.
        #expect((0..<10).map { CountBell.focusNumber(index: $0, of: 10) } == Array(1...10))
        #expect((0..<5).map { CountBell.focusNumber(index: $0, of: 5) } == [1, 3, 6, 8, 10])
    }

    @Test func aStrikeRingsOutAndStaysSoft() {
        let rate = 8_000.0
        let bell = CountBell.focusStrike(index: 2, of: 5, sampleRate: rate)
        #expect(bell.count == Int(CountBell.focusRing * rate))
        let peak = bell.map { abs($0) }.max() ?? 0
        #expect(peak > 0.02 && peak < 0.1)
        // Down by about 60 dB at its end: no click when it stops.
        #expect(bell.suffix(100).map { abs($0) }.max() ?? 1 < peak / 500)
        let sequence = CountBell.focusSequence(count: 5, spacing: 1, sampleRate: rate)
        #expect(sequence.count == Int(4 * rate) + bell.count)
    }

    @Test func aSitWithBellsRingsOneAtEachFocusAndNoTone() {
        let plan = SessionPlan(minutes: 1, pattern: nil, focuses: 4, leadIn: 1)
        let bells = render(plan, focusBells: true)
        let tones = render(plan, focusBells: false)
        let rate = 8_000.0
        let firstFocus = Int(plan.leadIn * rate)
        // Quiet before the first focus.
        #expect(bells[..<(firstFocus - 10)].allSatisfy { $0 == 0 })
        // The bells and the tone are different sounds, so one stands in for the other.
        let window = firstFocus..<(firstFocus + Int(rate))
        #expect(zip(bells[window], tones[window]).contains { abs($0 - $1) > 0.001 })
        // A bell is struck as the second focus begins.
        let second = Int((plan.leadIn + plan.focusSeconds) * rate)
        let before = bells[(second - 400)..<second].map { abs($0) }.max() ?? 0
        let after = bells[(second + 100)..<(second + 500)].map { abs($0) }.max() ?? 0
        #expect(after > before * 1.5)
    }

    private func render(_ plan: SessionPlan, focusBells: Bool) -> [Float] {
        let rate = 8_000.0
        let voice = CueVoice(plan: plan, clock: AudioClock(sampleRate: rate),
                             background: BackgroundSound(kind: .off), focusBells: focusBells)
        let frames = Int((plan.leadIn + plan.focusSeconds + 1) * rate)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }
}
