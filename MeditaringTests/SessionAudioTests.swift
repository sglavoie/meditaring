import AVFoundation
import Testing
@testable import Meditaring

/// What a meditator hears but can't see: sounds start when the plan says, nothing clips, muting
/// and pausing behave, and the breath is handed back before the bell. Each test renders only a
/// few seconds around the moment it checks, since Debug renders slowly.
struct SessionAudioTests {
    static let rate = 48_000.0
    /// How far a sound may start from its planned moment.
    static let onsetTolerance = 0.010

    // MARK: Timing

    @Test func theClosingBellRingsWhenThePlanSays() throws {
        let plan = SessionPlan(minutes: 1, pattern: nil)
        let (voice, clock) = RenderedSit.voice(plan, startAt: plan.totalDuration - 1)
        let sit = RenderedSit(voice, clock: clock, seconds: 2)
        let onset = try #require(sit.onset())
        #expect(onset >= plan.totalDuration - 1 / Self.rate)
        #expect(onset - plan.totalDuration < Self.onsetTolerance)
    }

    @Test func aMinuteBellRingsWhenThePlanSays() throws {
        let plan = SessionPlan(minutes: 3, pattern: nil, minuteBells: true)
        let bell = try #require(plan.minuteBell(at: plan.leadIn + 61))
        #expect(bell.minute == 1)
        let (voice, clock) = RenderedSit.voice(plan, startAt: bell.time - 1)
        let sit = RenderedSit(voice, clock: clock, seconds: 2)
        let onset = try #require(sit.onset())
        #expect(onset >= bell.time - 1 / Self.rate)
        #expect(onset - bell.time < Self.onsetTolerance)
    }

    @Test func aFocusMovesWhenThePlanSays() throws {
        let plan = SessionPlan(minutes: 1, pattern: nil, focuses: 3)
        let start = try #require(plan.focusStart(at: plan.leadIn + plan.focusSeconds + 1))
        #expect(start == plan.leadIn + plan.focusSeconds)
        let (voice, clock) = RenderedSit.voice(plan, startAt: start - 1)
        let sit = RenderedSit(voice, clock: clock, seconds: 2)
        let onset = try #require(sit.onset())
        #expect(onset >= start - 1 / Self.rate)
        #expect(onset - start < Self.onsetTolerance)
    }

    // MARK: No clipping

    static let bowl = BackgroundSound(kind: .bowl, volume: 1, fadeAfter: nil)
    static let seed: UInt64 = 0x5EED

    /// What one loud overlap rendered, by the mono mix and by its parts.
    struct Overlap {
        let mono: RenderedSit
        let stems: [[Float]]
        /// Sit time of the first stem sample.
        let stemsStart: Double
        /// The loudest the mix got before it was clamped.
        let loudestMix: Double
        /// Returns ringing at the moment everything lands together.
        let ringing: Int

        /// One stem between `from` and `to`, in sit time.
        func stem(_ stem: SitStem, from: Double, to: Double) -> ArraySlice<Float> {
            let samples = stems[stem.rawValue]
            let a = Int(((from - stemsStart) * SessionAudioTests.rate).rounded())
            let b = Int(((to - stemsStart) * SessionAudioTests.rate).rounded())
            return samples[max(0, a)..<min(samples.count, b)]
        }

        func peak(_ stem: SitStem, from: Double, to: Double) -> Float {
            self.stem(stem, from: from, to: to).map(abs).max() ?? 0
        }

        func backgroundPeak(from: Double, to: Double) -> Float {
            [SitStem.background, .bowlsLeft, .bowlsRight].map { peak($0, from: from, to: to) }.max() ?? 0
        }
    }

    /// The closest two returns can be: presses nearer together count once.
    static let returnSpacing = CatchLog().minimumSpacing

    /// The frames at which the `CueVoice.ringingReturns` returns are asked for, each one just before
    /// a one-frame render, as close together as returns can be, the last ending at `t0`.
    static func returnFrames(t0: Double) -> [Int] {
        let t0Frame = Int((t0 * rate).rounded())
        let spacing = Int((returnSpacing * rate).rounded())
        let count = CueVoice.ringingReturns
        return (0..<count).map { t0Frame - 1 - (count - 1 - $0) * spacing }
    }

    /// How many of those returns are still ringing at `t0`, for a sound `length` frames long.
    static func stillRinging(t0: Double, length: Int) -> Int {
        let t0Frame = Int((t0 * rate).rounded())
        return returnFrames(t0: t0).filter { t0Frame - 1 - $0 < length - 1 }.count
    }

    /// Joins the sit with the opening fade and the bowl's swell long done by the first return, rings
    /// `CueVoice.ringingReturns` returns as close together as they can be, the last in the frame
    /// before `t0`, each queued before a one-frame render of its own, then plays on two seconds past
    /// `t0`. `strike`, for the synthetic case only, rings a minute bell at that frame whatever the
    /// plan says.
    static func overlap(_ plan: SessionPlan, t0: Double, returnSound: ReturnSound,
                        strike: Int? = nil) -> Overlap {
        let returns = returnFrames(t0: t0)
        let startAt = Double(returns[0]) / rate - 0.4
        precondition(startAt <= t0 - (CueVoice.noiseFadeSeconds + 0.5))
        func make() -> (CueVoice, AudioClock) {
            let clock = AudioClock(sampleRate: rate)
            let voice = if let strike {
                CueVoice(plan: plan, clock: clock, background: bowl, minuteBell: .standard,
                         returnSound: returnSound, startAt: startAt, backgroundSeed: seed, minuteBellStrike: strike)
            } else {
                CueVoice(plan: plan, clock: clock, background: bowl, minuteBell: .standard,
                         returnSound: returnSound, startAt: startAt, backgroundSeed: seed)
            }
            return (voice, clock)
        }
        /// Plays the sequence, handing each render call's frame count to `render`; returns the
        /// returns ringing at `t0`.
        func play(_ voice: CueVoice, _ clock: AudioClock, render: (Int) -> Void) -> Int {
            for frame in returns {
                render(frame - clock.framesRendered.load(ordering: .relaxed))
                clock.chimeRequests.add(1, ordering: .relaxed)
                render(1)
            }
            precondition(clock.framesRendered.load(ordering: .relaxed) == Int((t0 * rate).rounded()))
            let ringing = voice.ringingReturnCount
            render(Int(2 * rate))
            return ringing
        }

        let (monoVoice, monoClock) = make()
        let monoStart = monoClock.elapsed
        var samples: [Float] = []
        let ringing = play(monoVoice, monoClock) { samples += RenderedSit.mono(monoVoice, frames: $0, sampleRate: rate) }

        let (stemVoice, stemClock) = make()
        let stemsStart = stemClock.elapsed
        var stems = SitStem.allCases.map { _ in [Float]() }
        _ = play(stemVoice, stemClock) { frames in
            for (i, part) in RenderedSit.stems(stemVoice, frames: frames).enumerated() { stems[i] += part }
        }
        return Overlap(mono: RenderedSit(samples: samples, sampleRate: rate, start: monoStart), stems: stems,
                       stemsStart: stemsStart, loudestMix: monoVoice.loudestMix, ringing: ringing)
    }

    /// The returns that should be ringing at `t0`: all of them for a sound that outlasts their
    /// spread, fewer for a short one.
    static func expectRinging(_ overlap: Overlap, t0: Double, returnSound: ReturnSound) {
        let expected = stillRinging(t0: t0, length: returnSound.samples(sampleRate: rate).count)
        #expect(overlap.ringing == expected)
        if returnSound.seconds > returnSpacing * Double(CueVoice.ringingReturns) {
            #expect(overlap.ringing == CueVoice.ringingReturns)
        }
    }

    /// Strictly under full scale both as played and before the output was clamped, so limiting
    /// can't hide a mix that saturated.
    static func expectNoClipping(_ overlap: Overlap) {
        #expect(overlap.mono.peak() < 1)
        #expect(overlap.loudestMix < 1)
        #expect(overlap.loudestMix > 0)
    }

    /// A synthetic stress test, not a sit anyone can have: the plan keeps minute bells
    /// `SessionPlan.minuteBellClearance` away from the closing bell, so here a test-only strike
    /// rings one at the closing bell anyway, over a bowl at full volume and every return still ringing.
    @Test(arguments: ReturnSoundTests.heard)
    func theLoudestPossibleMomentDoesNotClip(returnSound: ReturnSound) {
        let plan = SessionPlan(minutes: 1, pattern: nil, minuteBells: true)
        let t0 = plan.totalDuration
        #expect(plan.minuteBell(at: t0 + 1) == nil)
        let strike = Int((t0 * Self.rate).rounded())
        let overlap = Self.overlap(plan, t0: t0, returnSound: returnSound, strike: strike)
        Self.expectNoClipping(overlap)
        Self.expectRinging(overlap, t0: t0, returnSound: returnSound)

        // Every source is sounding in the overlap.
        let window = (t0, t0 + 0.5)
        #expect(overlap.peak(.returns, from: window.0, to: window.1) > 0.01)
        #expect(overlap.backgroundPeak(from: window.0, to: window.1) > 0.001)
        // The bells stem carries the minute bell and the closing bell together: take away the
        // minute bell's own samples and the closing bell is what's left.
        let minute = MinuteBell.standard.samples(sampleRate: Self.rate)
        let bells = overlap.stem(.bells, from: window.0, to: window.1)
        let minutePart = minute.prefix(bells.count)
        let closingPart = zip(bells, minutePart).map { $0 - $1 }
        #expect(minutePart.map(abs).max() ?? 0 > 0.01)
        #expect(closingPart.map(abs).max() ?? 0 > 0.01)
        // Before t0 neither bell has rung.
        #expect(overlap.peak(.bells, from: t0 - 1, to: t0) == 0)
    }

    /// A one-minute sit leaves out the minute bell at its closing bell; the bell rings over a full
    /// bowl and every return at once without clipping.
    @Test(arguments: ReturnSoundTests.heard)
    func theClosingBellOverABowlAndReturnsDoesNotClip(returnSound: ReturnSound) {
        let plan = SessionPlan(minutes: 1, pattern: nil, minuteBells: true)
        let t0 = plan.totalDuration
        #expect(plan.minuteBell(at: t0 + 1) == nil)
        let overlap = Self.overlap(plan, t0: t0, returnSound: returnSound)
        Self.expectNoClipping(overlap)
        Self.expectRinging(overlap, t0: t0, returnSound: returnSound)
        #expect(overlap.peak(.bells, from: t0 - 1, to: t0) == 0)
        #expect(overlap.peak(.bells, from: t0, to: t0 + 0.5) > 0.01)
        #expect(overlap.peak(.returns, from: t0, to: t0 + 0.5) > 0.01)
        #expect(overlap.backgroundPeak(from: t0, to: t0 + 0.5) > 0.001)
    }

    /// A two-minute sit rings its first minute bell, well clear of the closing bell, which still
    /// leaves out the second; that bell rings over a full bowl and every return without clipping.
    @Test(arguments: ReturnSoundTests.heard)
    func aMinuteBellOverABowlAndReturnsDoesNotClip(returnSound: ReturnSound) throws {
        let plan = SessionPlan(minutes: 2, pattern: nil, minuteBells: true)
        let bell = try #require(plan.minuteBell(at: plan.leadIn + 61))
        #expect(plan.totalDuration - bell.time >= SessionPlan.minuteBellClearance)
        #expect(plan.minuteBell(at: plan.totalDuration + 1) == nil)
        #expect(plan.minuteBell(at: plan.totalDuration - 1)?.time == bell.time)
        let t0 = bell.time
        let overlap = Self.overlap(plan, t0: t0, returnSound: returnSound)
        Self.expectNoClipping(overlap)
        Self.expectRinging(overlap, t0: t0, returnSound: returnSound)
        // The bells stem is the minute bell alone, sample for sample.
        let bells = overlap.stem(.bells, from: t0, to: t0 + 1)
        let minute = MinuteBell.standard.samples(sampleRate: Self.rate).prefix(bells.count)
        #expect(zip(bells, minute).map { abs($0 - $1) }.max() ?? 1 < 1e-6)
        #expect(minute.map(abs).max() ?? 0 > 0.01)
        #expect(overlap.peak(.returns, from: t0, to: t0 + 0.5) > 0.01)
        #expect(overlap.backgroundPeak(from: t0, to: t0 + 0.5) > 0.001)
    }

    // MARK: Mute and pause

    /// A paced sit, joined at the end of an inhale, with the breath clearly heard.
    static func breathing() -> (SessionPlan, CueVoice, AudioClock) {
        let plan = SessionPlan(minutes: 1, pattern: .cyclicSigh())
        let (voice, clock) = RenderedSit.voice(plan, startAt: plan.leadIn + 3.5)
        return (plan, voice, clock)
    }

    /// The steepest the breath itself ever moves between neighbouring samples, over a whole breath
    /// played straight through. A fade that clicked would jump much further than this.
    static func steadiestStep() -> Float {
        let (plan, voice, clock) = breathing()
        return RenderedSit(voice, clock: clock, seconds: plan.pattern!.cycle).largestStep
    }

    @Test func mutedTheClockRunsOnInSilence() {
        let (_, voice, clock) = Self.breathing()
        let before = RenderedSit(voice, clock: clock, seconds: 2)
        #expect(before.rms() > 0.005)
        clock.muted.store(true, ordering: .relaxed)
        let muted = RenderedSit(voice, clock: clock, seconds: 3)
        #expect(clock.elapsed == muted.end)
        #expect(muted.end - before.start == 5)
        // Once the mute has faded the sound away, nothing is heard, though the breath goes on.
        #expect(muted.peak(from: muted.start + CueVoice.muteFadeSeconds) < 1e-4)
        clock.muted.store(false, ordering: .relaxed)
        let back = RenderedSit(voice, clock: clock, seconds: 2)
        #expect(back.rms(from: back.start + CueVoice.muteFadeSeconds) > 0.002)
        let whole = RenderedSit(samples: before.samples + muted.samples + back.samples, sampleRate: Self.rate,
                                start: before.start)
        #expect(whole.largestStep <= Self.steadiestStep() * 1.05)
    }

    @Test func pausedTheClockAndBreathStandStillAndFadeWithoutAClick() {
        let (plan, voice, clock) = Self.breathing()
        let playing = RenderedSit(voice, clock: clock, seconds: 2)
        #expect(playing.peak() > 0.03)
        clock.paused.store(true, ordering: .relaxed)
        let fading = RenderedSit(voice, clock: clock, seconds: 1)
        // The fade-out is the only time a pause adds.
        let pausedAt = clock.elapsed
        #expect(pausedAt - fading.start <= CueVoice.fadeSeconds + 1 / Self.rate)
        #expect(fading.peak(from: fading.start + CueVoice.fadeSeconds + 0.01) == 0)
        let moment = plan.moment(at: pausedAt)
        let still = RenderedSit(voice, clock: clock, seconds: 2)
        #expect(still.peak() == 0)
        #expect(clock.elapsed == pausedAt)
        #expect(plan.moment(at: clock.elapsed) == moment)
        clock.paused.store(false, ordering: .relaxed)
        let resumed = RenderedSit(voice, clock: clock, seconds: 2)
        #expect(clock.elapsed - pausedAt == 2)
        #expect(resumed.peak() > 0.03)
        // Faded in, not snapped back: the first millisecond is far quieter than what follows.
        #expect(resumed.peak(to: resumed.start + 0.001) < 0.01)
        let whole = RenderedSit(samples: playing.samples + fading.samples + still.samples + resumed.samples,
                                sampleRate: Self.rate, start: playing.start)
        #expect(whole.largestStep <= Self.steadiestStep() * 1.05)
    }

    // MARK: Haptics only

    @Test func withHapticsOnlyEveryFrameIsSilent() {
        let plan = SessionPlan(minutes: 2, pattern: .cyclicSigh(), minuteBells: true)
        for t in [plan.leadIn + 60, plan.totalDuration] {
            let (voice, clock) = RenderedSit.voice(plan, startAt: t - 1, background: Self.bowl, audible: false)
            clock.chimeRequests.add(1, ordering: .relaxed)
            let sit = RenderedSit(voice, clock: clock, seconds: 2)
            #expect(sit.samples.allSatisfy { $0 == 0 })
            #expect(clock.elapsed == sit.end)
            let stems = RenderedSit.stems(voice, frames: Int(Self.rate))
            #expect(stems.allSatisfy { $0.allSatisfy { $0 == 0 } })
        }
    }

    // MARK: The breath handed back

    /// The level of one whole breath starting at sit time `t`.
    static func breathLevel(_ plan: SessionPlan, at t: Double) -> Double {
        let (voice, clock) = RenderedSit.voice(plan, startAt: t)
        return RenderedSit(voice, clock: clock, seconds: plan.pattern!.cycle).rms()
    }

    @Test func theBreathFadesAwayOverTheReleaseBeforeTheBell() {
        let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh())
        let cycle = plan.pattern!.cycle
        let releaseStart = plan.totalDuration - plan.releaseDuration
        #expect(plan.releaseDuration > 2 * cycle)
        // Breaths that start on a whole breath, so each is measured from the same point.
        func breath(before t: Double) -> Double {
            plan.leadIn + ((t - plan.leadIn) / cycle).rounded(.down) * cycle - cycle
        }
        let full = Self.breathLevel(plan, at: breath(before: releaseStart))
        let middle = Self.breathLevel(plan, at: breath(before: releaseStart + plan.releaseDuration / 2))
        let last = Self.breathLevel(plan, at: plan.totalDuration - cycle)
        #expect(full > 0.01)
        #expect(middle < 0.9 * full)
        #expect(middle > 3 * last)
        #expect(last < 0.1 * full)
        // The very last second before the bell is all but silent.
        let (voice, clock) = RenderedSit.voice(plan, startAt: plan.totalDuration - 1)
        let end = RenderedSit(voice, clock: clock, seconds: 1)
        #expect(end.peak() < 0.001)
    }

    @Test func anOpenEndedSitStaysPacedThroughout() {
        let plan = SessionPlan(minutes: nil, pattern: .cyclicSigh())
        let cycle = plan.pattern!.cycle
        #expect(plan.releaseDuration == 0)
        #expect(plan.breathCue(at: plan.totalDuration - 1) == 1)
        let (voice, clock) = RenderedSit.voice(plan, startAt: plan.leadIn + cycle)
        let early = RenderedSit(voice, clock: clock, seconds: 2 * cycle).rms(window: cycle)
        let late = Self.breathLevel(plan, at: plan.totalDuration - cycle)
        #expect(early.count == 2)
        #expect(early[0] > 0.01)
        #expect(abs(early[1] / early[0] - 1) < 0.02)
        #expect(abs(late / early[0] - 1) < 0.05)
    }
}
