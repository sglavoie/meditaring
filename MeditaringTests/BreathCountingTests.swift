import AVFoundation
import Testing
@testable import Meditaring

/// Natural breath's count to ten, its bells, and box breathing's presets.
struct BreathCountingTests {
    let plan = SessionPlan(minutes: 5, pattern: nil, countSeconds: 6)

    // MARK: The setting

    @Test func countingRoundTripsAndRejectsOutOfRange() {
        let counting = BreathCounting(isOn: true, seconds: 8, bells: true, taps: false)
        #expect(counting.rawValue == "1,8,1,0")
        #expect(BreathCounting(rawValue: counting.rawValue) == counting)
        // The form from before taps could be turned off reads with taps on.
        #expect(BreathCounting(rawValue: "1,8,0") == BreathCounting(isOn: true, seconds: 8, bells: false, taps: true))
        // Neither bells nor taps can't be: the taps stay on.
        #expect(BreathCounting(rawValue: "1,8,0,0")?.taps == true)
        #expect(BreathCounting(isOn: true, seconds: 8, bells: false, taps: false).taps)
        #expect(BreathCounting(rawValue: "1,8,1,2") == nil)
        #expect(BreathCounting(rawValue: "1,2,1") == nil)
        #expect(BreathCounting(rawValue: "1,16,1") == nil)
        #expect(BreathCounting(rawValue: "2,6,1") == nil)
        #expect(BreathCounting(rawValue: "1,6") == nil)
        // Off by default, with bells and taps ready for when it's turned on.
        #expect(BreathCounting() == BreathCounting(isOn: false, seconds: 6, bells: true, taps: true))
        #expect(BreathCounting().perMinute == 10)
    }

    @Test func onlyNaturalBreathCounts() {
        #expect(SessionMode.allCases.filter(\.countsBreaths) == [.natural])
        // A paced sit, or one moving through focuses, ignores a count asked of it.
        #expect(SessionPlan(minutes: 5, pattern: .cyclicSigh(), countSeconds: 6).countSeconds == nil)
        #expect(SessionPlan(minutes: 5, pattern: nil, focuses: 5, countSeconds: 6).countSeconds == nil)
        #expect(SessionPlan(minutes: 5, pattern: nil, countSeconds: 0).countSeconds == nil)
    }

    // MARK: The plan

    @Test func countsOneToTenThenStartsAgain() {
        let start = plan.leadIn
        #expect(plan.moment(at: 1).count == 0)
        #expect(plan.moment(at: start).count == 1)
        #expect(plan.moment(at: start + 5.9).count == 1)
        #expect(plan.moment(at: start + 6).count == 2)
        #expect(plan.moment(at: start + 9 * 6 + 1).count == 10)
        #expect(plan.moment(at: start + 10 * 6 + 1).count == 1)
        #expect(plan.moment(at: start + 10 * 6 + 1).phase == .open)
        let count = plan.count(at: start + 63)
        #expect(count?.number == 1 && count?.index == 10 && count?.start == start + 60)
    }

    @Test func stopsCountingAtTheBell() {
        #expect(plan.moment(at: plan.totalDuration).count == 0)
        #expect(plan.count(at: plan.totalDuration) == nil)
        let sittingOn = SessionPlan(minutes: 5, pattern: nil, continuesAfterBell: true, countSeconds: 6)
        #expect(sittingOn.moment(at: sittingOn.totalDuration + 30).count == 0)
    }

    @Test func handsTheCountBackBeforeTheBell() {
        #expect(plan.releaseDuration == SessionPlan.releaseSeconds)
        #expect(plan.breathCue(at: plan.leadIn) == 1)
        #expect(plan.breathCue(at: plan.totalDuration - 1) < 0.01)
        // Without a count there's nothing to hand back; open-ended, no bell to hand it back before.
        #expect(SessionPlan(minutes: 5, pattern: nil).releaseDuration == 0)
        #expect(SessionPlan(minutes: nil, pattern: nil, countSeconds: 6).releaseDuration == 0)
    }

    // MARK: The bells

    @Test func bellsClimbFromLowToHighWithinC() {
        let pitches = (1...10).map(CountBell.frequency)
        #expect(pitches == pitches.sorted() && Set(pitches).count == 10)
        #expect(pitches.first == 196 && pitches.last! < 700)
        // Every pitch is a C major pentatonic note: C, D, E, G or A.
        let pentatonic: Set<Int> = [0, 2, 4, 7, 9]
        for pitch in pitches {
            let semitones = Int((12 * log2(pitch / 261.63)).rounded())
            #expect(pentatonic.contains((semitones % 12 + 12) % 12))
        }
    }

    @Test func bellsStaySoftAndRingAboutUntilTheNextCount() {
        let peak = (0..<4_800).map { abs(CountBell.sample(number: 1, dt: Double($0) / 48_000, ring: 7)) }.max()!
        #expect(peak > 0.02 && peak < 0.05)
        #expect(CountBell.sample(number: 1, dt: 7, ring: 7) == 0)
        #expect(CountBell.ringSeconds(pace: 6) > 6)
        #expect(abs(CountBell.ringSeconds(pace: 3) - 3.6) < 1e-9)
        #expect(CountBell.ringSeconds(pace: 2) == CountBell.minimumRing)
        #expect(CountBell.ringSeconds(pace: 15) == CountBell.maximumRing)
    }

    @Test func aPreviewedCountCarriesThePreviousBellUnderIt() {
        let alone = CountBell.strike(number: 2, pace: 6, sampleRate: 48_000)
        #expect(alone.count == Int(CountBell.ringSeconds(pace: 6) * 48_000))
        #expect(alone.map(abs).max()! > 0.02)
        // The same as the sit's bell, sample for sample.
        let at = 4_800
        #expect(abs(Double(alone[at]) - CountBell.sample(number: 2, dt: Double(at) / 48_000, ring: CountBell.ringSeconds(pace: 6))) < 1e-6)
        let carried = CountBell.strike(number: 2, pace: 6, previous: (1, 6, 6), sampleRate: 48_000)
        let tail = CountBell.sample(number: 1, dt: 6 + Double(at) / 48_000, ring: CountBell.ringSeconds(pace: 6))
        #expect(abs(Double(carried[at] - alone[at]) - tail) < 1e-6)
        #expect(tail != 0)
    }

    private func render(_ plan: SessionPlan, countBells: Bool, seconds: Double) -> [Float] {
        let clock = AudioClock(sampleRate: 48_000)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .off), countBells: countBells)
        let frames = Int(seconds * 48_000)
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }

    @Test func aCountedSitRingsOnlyOnceItsBreathingBegins() {
        let samples = render(plan, countBells: true, seconds: 20)
        let leadIn = Int(plan.leadIn * 48_000)
        #expect(samples[..<leadIn].allSatisfy { $0 == 0 })
        #expect(samples[leadIn...].map(abs).max()! > 0.02)
    }

    @Test func aCountedSitWithoutBellsIsQuiet() {
        #expect(render(plan, countBells: false, seconds: 20).allSatisfy { $0 == 0 })
    }

    // MARK: The taps

    @Test func tapsAreHardAtOneAndSoftElsewhereWheneverTheyCome() {
        // Taps on: hard at one, soft at the rest, with the bells heard or not.
        for heard in [true, false] {
            #expect(SessionController.countTap(1, taps: true, bellHeard: heard) == .hard)
            #expect((2...10).allSatisfy { SessionController.countTap($0, taps: true, bellHeard: heard) == .soft })
        }
        // Taps off: the bells carry the count while they're heard.
        #expect((1...10).allSatisfy { SessionController.countTap($0, taps: false, bellHeard: true) == nil })
        // Unheard (silent, face down), the taps take over anyway, so the count is never lost.
        #expect(SessionController.countTap(1, taps: false, bellHeard: false) == .hard)
        #expect(SessionController.countTap(4, taps: false, bellHeard: false) == .soft)
        // The one stands out: stronger and sharper.
        let hard = SessionHaptics.countOneTap[0], soft = SessionHaptics.countTap[0]
        #expect(hard.1 >= 2 * soft.1 && hard.2 > soft.2)
    }

    // MARK: The recipe line

    @Test func theRecipeNamesTheCount() {
        let both = BreathCounting(isOn: true, seconds: 6, bells: true, taps: true)
        #expect(SitRecipe(mode: .natural, counting: both, remindsToAllow: false).line == "Count to 10 with bells and taps, 6 s each")
        let bells = BreathCounting(isOn: true, seconds: 6, bells: true, taps: false)
        #expect(SitRecipe(mode: .natural, counting: bells, remindsToAllow: false).line == "Count to 10 with bells, 6 s each")
        let taps = BreathCounting(isOn: true, seconds: 6, bells: false, taps: true)
        #expect(SitRecipe(mode: .natural, counting: taps).line == "Count to 10 with taps, 6 s each · \u{201C}let it be\u{201D} midway")
        #expect(SitRecipe(mode: .natural, counting: BreathCounting(), remindsToAllow: false).line == "Quiet until the bell")
    }

    // MARK: Box presets

    @Test func presetsAreValidCountsAndBoxIsTheDefault() {
        #expect(BoxPreset.box.timing == BoxTiming())
        #expect(BoxPreset.matching(BoxTiming()) == .box)
        #expect(BoxPreset.matching(BoxTiming(inhale: 5, holdIn: 0, exhale: 5, holdOut: 0)) == .resonance)
        #expect(BoxPreset.matching(BoxTiming(inhale: 4, holdIn: 4, exhale: 5, holdOut: 4)) == nil)
        for preset in BoxPreset.allCases {
            // Each survives being saved, and none earns a warning under its counts.
            #expect(BoxTiming(rawValue: preset.timing.rawValue) == preset.timing)
            #expect(!preset.timing.exhaleIsShort && !preset.timing.holdIsLong)
        }
        // Resonance is six breaths a minute.
        #expect(BreathPattern.box(BoxPreset.resonance.timing).cycle == 10)
    }

    /// Counting with taps alone, synced from an iPhone, rings its bells where there are no haptics,
    /// so the count is never lost.
    @Test func noHapticsKeepsTheBells() {
        let defaults = UserDefaults(suiteName: #function)!
        defaults.removePersistentDomain(forName: #function)
        defaults.set(BreathCounting(isOn: true, seconds: 6, bells: false, taps: true).rawValue, forKey: BreathCounting.storageKey)
        #expect(!BreathCounting.saved(defaults: defaults, haptics: true).bells)
        #expect(BreathCounting.saved(defaults: defaults, haptics: false).bells)
    }
}
