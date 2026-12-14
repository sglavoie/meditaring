import SwiftData
import SwiftUI

extension SessionController {
    func tick() {
        switch stage {
        case .running:
            guard let clock = audio?.clock else { return }
            let previous = moment.phase
            let previousFocus = moment.focus
            let previousCount = moment.count
            let previousBell = plan.minuteBell(at: elapsed)?.minute
            let previousElapsed = elapsed
            elapsed = clock.elapsed
            moment = plan.moment(at: elapsed)
            if moment.phase != previous || moment.focus != previousFocus {
                if feelsCues || (feelsBreath && moment.phase.isBreathStep) {
                    haptics.cue(moment.phase, strength: moment.phase.isBreathStep ? plan.breathCue(at: elapsed) : 1)
                }
                if moment.phase == .focus { speakFocus() }
                if moment.phase == .closing { speakWish() }
            }
            if moment.count != previousCount, moment.count > 0 { cueCount(moment.count) }
            if let at = plan.reminderAt, previousElapsed < at, elapsed >= at { speakReminder() }
            // The minute bell rings from the audio; a silent sit feels it instead.
            if silenced, let bell = plan.minuteBell(at: elapsed)?.minute, bell != previousBell {
                haptics.minute()
            }
            if moment.phase == .finished {
                finish(completed: true)
                return
            }
            if moment.phase == .overtime {
                if previous != .overtime {
                    // The bell rings from the audio; a silent sit feels it instead. Then it carries on.
                    if silenced { haptics.closing() }
                    remote.enterOvertime(elapsed: elapsed)
                    live.overtime(elapsed: elapsed, total: plan.totalDuration)
                    save()
                }
                if elapsed >= plan.totalDuration + SessionPlan.overtimeLimit {
                    finish(completed: true, endedAtOvertimeLimit: true)
                    return
                }
            }
        case .paused:
            pauseElapsed = pauses.current(now: wallNow)
            if pauseElapsed >= PauseLog.limitSeconds {
                finish(completed: false, endedWhilePaused: true)
                return
            }
        case .idle, .checkingIn, .resting, .finished:
            return
        }
        if ContinuousClock.now - lastSaved >= .seconds(10) { save() }
    }

    /// A counted breath begins. With taps on, a hard tap marks the count back at one, so the loop
    /// is clear with eyes closed, and a soft tap every other count, so it can be followed by touch.
    /// They're the meditator's own choice for this count, so they come even in a sit that plays
    /// sound only. With taps off the bells carry the count, unless they can't be heard, the sit
    /// silent or the phone face down: then the taps come anyway, so the count is never lost.
    private func cueCount(_ number: Int) {
        let strength = plan.breathCue(at: elapsed)
        switch Self.countTap(number, taps: countTaps, bellHeard: countBells && !silenced) {
        case .hard: haptics.countOne(strength: strength)
        case .soft: haptics.count(strength: strength)
        case nil: break
        }
    }

    enum CountTap { case hard, soft }

    /// The tap for the count `number`, as `cueCount` explains; nil for none.
    nonisolated static func countTap(_ number: Int, taps: Bool, bellHeard: Bool) -> CountTap? {
        guard taps || !bellHeard else { return nil }
        return number == 1 ? .hard : .soft
    }

    func finish(completed: Bool, endedWhilePaused: Bool = false, endedAtOvertimeLimit: Bool = false) {
        guard isSitting else { return }
        // Ending at the bell lets it ring out while the background sound fades under it.
        let atBell = moment.phase == .finished
        stopSitting(fadesOut: !atBell, closingTaps: atBell && silenced)

        let sitSeconds = plan.sitSeconds(elapsed: elapsed)
        ticker = nil
        // A sit ended any time after the bell, from the paused screen too, was sat in full. An
        // open-ended sit has no bell to reach: ending it is how it's meant to end, so it's complete
        // whenever it's long enough to keep.
        let completed = completed || elapsed >= plan.totalDuration
            || (plan.isOpenEnded && sitSeconds >= Sit.minimumSeconds)
        let extraSeconds = plan.extraSeconds(sitSeconds: sitSeconds)
        let saved = completed || sitSeconds >= Sit.minimumSeconds
        if let sit, let context {
            if !saved {
                context.delete(sit)
            } else {
                sit.sitSeconds = sitSeconds
                sit.extraSeconds = extraSeconds
                sit.catchOffsets = catches.offsets
                sit.completed = completed
                sit.pauses = pauses.pauses
            }
            try? context.save()
            if saved { health.save(sit.snapshot) }
        }
        let moodBefore = Mood(stored: sit?.moodBefore)
        finishedSit = saved ? sit : nil
        sit = nil

        let breaths = plan.pattern == nil ? nil : (completed ? plan.guidedCycles : moment.cycleIndex)
        let summary = SitSummary(mode: mode,
                                     minutes: sitSeconds / 60,
                                     extraMinutes: extraSeconds / 60,
                                     breaths: breaths,
                                     returns: catchCount,
                                     completed: completed,
                                     saved: saved,
                                     pauses: pauses.pauses,
                                     endedWhilePaused: endedWhilePaused,
                                     endedAtOvertimeLimit: endedAtOvertimeLimit,
                                     endedAtOpenLimit: plan.isOpenEnded && atBell,
                                     asksMood: ratesMood && saved,
                                     moodBefore: moodBefore,
                                     silent: hapticsOnly,
                                     night: DayLight.isNight())
        // A sit that ended on its own, at the bell or at a limit, may end with the eyes still closed:
        // the screen stays dark until the phone is picked up or tapped. One ended by hand had them open.
        if saved && (atBell || endedAtOvertimeLimit) {
            stage = .resting(summary)
            pickUp.start { [weak self] in self?.eyesOpened() }
            #if DEBUG
            if DebugSit.opensSummary {
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(1))
                    self?.eyesOpened()
                }
            }
            #endif
        } else {
            stage = .finished(summary)
        }
    }

    /// Stops everything a sit runs: its clock, sound, voice, haptics and Live Activity. `fadesOut`
    /// fades the sound out gently; otherwise it rings out for a few seconds, as the bell does at
    /// the end. A silent sit stops at once either way. `closingTaps` plays the three closing taps
    /// before the haptics stop, which lets them finish.
    func stopSitting(fadesOut: Bool, closingTaps: Bool = false) {
        asksToDiscard = false
        discardPausedSit = false
        pauses.end(now: wallNow)
        ticker?.cancel()
        ticker = nil
        #if DEBUG
        debugReturns?.cancel()
        debugReturns = nil
        #endif
        remote.deactivate()
        live.end()
        faceDown.stop()
        UIApplication.shared.isIdleTimerDisabled = false
        if hapticsOnly {
            audio?.stop(after: .zero)
        } else if fadesOut {
            audio?.fadeOutAndStop()
        } else {
            audio?.stop(after: .seconds(6))
        }
        audio = nil
        speech?.stop()
        speech = nil
        if closingTaps { haptics.closing() }
        haptics.stop()
        isFaceDown = false
    }

    /// The phone was picked up or tapped after the bell: the summary comes up like dawn.
    func eyesOpened() {
        guard case .resting(var summary) = stage else { return }
        pickUp.stop()
        // Lamplight or daylight as it is now, which may be a while after the bell.
        summary.night = DayLight.isNight()
        stage = .finished(summary)
        DebugSoundtrack.mark("summary")
    }
}
