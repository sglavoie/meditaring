import AVFoundation
import Testing
@testable import Meditaring

struct BreathSetsTests {
    @Test func readsTakesFromTheirNames() {
        #expect(BreathSets.parse("breath-1--inhale-2")! == ("1", .inhale, "inhale-2"))
        #expect(BreathSets.parse("breath-soft--top-up")! == ("soft", .topUp, "top-up"))
        #expect(BreathSets.parse("breath-2--exhale")! == ("2", .exhale, "exhale"))
        #expect(BreathSets.parse("breath-2--exhaled") == nil)
        #expect(BreathSets.parse("breath-2--exhale-long") == nil)
        #expect(BreathSets.parse("breath---inhale") == nil)
        #expect(BreathSets.parse("1--feet") == nil)
        // The spoken focus names leave the breaths alone.
        #expect(VoiceSets.parse("breath-1--inhale") == nil)
        #expect(VoiceSets.parse("1--feet")! == ("1", "feet"))
    }

    let sets = BreathSets(takes: [
        "1": [.inhale: ["inhale"], .exhale: ["exhale"]],
        "2": [.inhale: ["inhale"], .topUp: ["top-up"], .exhale: ["exhale", "exhale-2"]],
        "3": [.inhale: ["inhale"], .topUp: ["top-up"], .exhale: ["exhale"]],
        "half": [.inhale: ["inhale"]],
    ])

    @Test func onlySetsWithBothBreathsAreUsable() {
        #expect(sets.usable == ["1", "2", "3"])
        #expect(!BreathSets(takes: ["half": [.exhale: ["exhale"]]]).isAvailable)
    }

    @Test func picksAnotherSetThanLastTime() {
        var random = SplitMixRandom(seed: 1)
        for _ in 0..<50 {
            #expect(sets.choose(needsTopUp: false, avoiding: "2", using: &random) != "2")
        }
        let one = BreathSets(takes: ["1": [.inhale: ["inhale"], .exhale: ["exhale"]]])
        #expect(one.choose(needsTopUp: false, avoiding: "1", using: &random) == "1")
    }

    @Test func aCyclicSighPrefersSetsWithATopUp() {
        var random = SplitMixRandom(seed: 2)
        for _ in 0..<50 {
            let set = sets.choose(needsTopUp: true, avoiding: "3", using: &random)
            #expect(set == "2")
        }
    }
}

struct BreathClipsTests {
    private let rate = 8_000.0

    private func noise(seconds: Double, seed: UInt64 = 7) -> [Float] {
        var random = SplitMix64(seed: seed)
        return (0..<Int(seconds * rate)).map { _ in Float(random.unit() * 2 - 1) * 0.5 }
    }

    private func rms(_ samples: ArraySlice<Float>) -> Double {
        (samples.reduce(0) { $0 + Double($1 * $1) } / Double(samples.count)).squareRoot()
    }

    @Test func everyTakeFitsItsStepExactly() {
        for seconds in [1.0, 2.5, 4, 9] {
            let length = Int(4 * rate)
            #expect(BreathClips.fit(noise(seconds: seconds), to: length, sampleRate: rate).count == length)
        }
    }

    @Test func stretchingKeepsTheBreathAsLoud() {
        let take = noise(seconds: 3)
        for target in [2.0, 4.5] {
            let fitted = BreathClips.fit(take, to: Int(target * rate), sampleRate: rate)
            let middle = fitted[fitted.count / 4 ..< fitted.count * 3 / 4]
            #expect(abs(rms(middle) - rms(take[...])) < 0.2 * rms(take[...]))
        }
    }

    @Test func aTakeFarTooShortLeavesQuietRatherThanSmearing() {
        let fitted = BreathClips.fit(noise(seconds: 1), to: Int(6 * rate), sampleRate: rate)
        // Slowed by at most double, so the last part of the step is quiet.
        #expect(fitted[Int(2.1 * rate)...].allSatisfy { $0 == 0 })
        #expect(rms(fitted[..<Int(1.5 * rate)]) > 0.1)
    }

    @Test func keepsTheTakesClosestToTheStep() {
        let takes = [noise(seconds: 1), noise(seconds: 4), noise(seconds: 5), noise(seconds: 12)]
        let kept = BreathClips.takes(from: takes, length: Int(4 * rate), sampleRate: rate)
        #expect(kept.count == 2)
        #expect(kept.allSatisfy { $0.count == Int(4 * rate) })
    }

    @Test func noTakePlaysTwiceInARow() {
        var random = SplitMix64(seed: 3)
        let order = BreathClips.order(takes: 3, breaths: 200, using: &random)
        #expect(order.count == 200)
        #expect(zip(order, order.dropFirst()).allSatisfy { $0 != $1 })
        #expect(Set(order) == [0, 1, 2])
        #expect(BreathClips.order(takes: 1, breaths: 4, using: &random) == [0, 0, 0, 0])
    }

    @Test func aSetWithoutAnExhaleBreathesNothing() {
        let plan = SessionPlan(minutes: 1, pattern: .box(BoxTiming()))
        #expect(!BreathClips(plan: plan, recordings: [.inhale: [noise(seconds: 4)]], sampleRate: rate, level: 1).isOn)
        #expect(!BreathClips(plan: SessionPlan(minutes: 1, pattern: nil),
                             recordings: [.inhale: [noise(seconds: 4)], .exhale: [noise(seconds: 4)]],
                             sampleRate: rate, level: 1).isOn)
    }

    @Test func aCyclicSighWithoutATopUpSipsFromTheInhale() {
        let plan = SessionPlan(minutes: 1, pattern: .cyclicSigh())
        let clips = BreathClips(plan: plan, recordings: [.inhale: [noise(seconds: 3)], .exhale: [noise(seconds: 6)]],
                                sampleRate: rate, level: 1)
        #expect(clips.topUp?.takes.first?.count == Int(rate))
    }

    /// The breath plays through the inhale and exhale, the holds are quiet, and no tone sounds.
    @Test func theSitBreathesInPlaceOfTheTones() {
        let plan = SessionPlan(minutes: 1, pattern: .box(BoxTiming()), leadIn: 0)
        let clips = BreathClips(plan: plan, recordings: [.inhale: [noise(seconds: 4)], .exhale: [noise(seconds: 4, seed: 9)]],
                                sampleRate: rate, level: 1)
        let samples = render(plan: plan, clips: clips, seconds: 16)
        let second = Int(rate)
        #expect(rms(samples[second..<3 * second]) > 0.1)           // breathing in
        #expect(rms(samples[5 * second..<7 * second]) < 0.001)     // holding, full
        #expect(rms(samples[9 * second..<11 * second]) > 0.1)      // breathing out
        #expect(rms(samples[13 * second..<15 * second]) < 0.001)   // holding, empty
    }

    @Test func oneBreathLastsOneCycle() {
        let sighs = CueVoice.oneBreath(pattern: .cyclicSigh(), breath: nil, level: 1, sampleRate: rate)
        #expect(sighs.count == Int(10 * rate))
        #expect((sighs.map(abs).max() ?? 0) > 0.01)
    }

    private func render(plan: SessionPlan, clips: BreathClips, seconds: Double) -> [Float] {
        let voice = CueVoice(plan: plan, clock: AudioClock(sampleRate: rate), background: BackgroundSound(kind: .off),
                             breathClips: clips)
        let frames = Int(seconds * rate)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }
}

/// `choose` takes any generator; this one is seedable, so the tests repeat.
private struct SplitMixRandom: RandomNumberGenerator {
    var inner: SplitMix64
    init(seed: UInt64) { inner = SplitMix64(seed: seed) }
    mutating func next() -> UInt64 { inner.next() }
}
