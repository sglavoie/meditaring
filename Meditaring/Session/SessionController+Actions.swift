import SwiftData
import SwiftUI

extension SessionController {
    func markCatch() {
        guard stage == .running, let clock = audio?.clock else { return }
        elapsed = clock.elapsed
        guard catches.record(at: elapsed) else { return }
        // A return is heard as its sound, or felt instead when the sit is silent. Vibration is
        // always felt, silent or not.
        let cue = ReturnCue(returnHeard: returnSound.isHeard, silenced: silenced)
        lastReturnChimed = cue == .heard
        switch cue {
        case .fading: haptics.returnedFading()
        case .felt: haptics.returned()
        case .heard: audio?.chime()
        }
    }

    /// Takes back the last return, as a double tap does, if it can still be: only the last one,
    /// once. It's heard as two falling notes, or felt as two light taps wherever a return would
    /// be felt instead of heard. Returns whether one was taken back.
    @discardableResult
    func undoCatch() -> Bool {
        guard stage == .running, catches.undoLast() else { return false }
        // Always to the audio, which has nothing to play when the sit is silent or returns are
        // only felt, and plays it faded out face down: the return's ring stops either way, so it
        // doesn't sound on once the phone is turned up.
        audio?.undoChime(cut: lastReturnChimed)
        if ReturnCue(returnHeard: returnSound.isHeard, silenced: silenced) != .heard {
            haptics.undone()
        }
        lastReturnChimed = false
        return true
    }

    /// A tap on the screen. Face down, the glass rests on the floor or a cushion, so it's ignored;
    /// a headset or Lock Screen press still counts.
    func screenTapped() {
        guard !isFaceDown else { return }
        markCatch()
    }

    /// A double tap on the screen, ignored face down for the same reason. Returns whether a
    /// return was taken back.
    @discardableResult
    func screenDoubleTapped() -> Bool {
        guard !isFaceDown else { return false }
        return undoCatch()
    }

    /// A two-finger tap on the screen, ignored face down for the same reason.
    func screenPaused() {
        guard !isFaceDown else { return }
        pause()
    }

    /// Pauses the sit, if it's running, and asks whether to discard it. Nothing is lost until the
    /// meditator says so, so a stray Command-Delete costs only a pause.
    func askToDiscard() {
        switch stage {
        case .running:
            pause()
            guard case .paused = stage else { return }
            discardPausedSit = true
        case .paused:
            discardPausedSit = false
        default:
            return
        }
        asksToDiscard = true
    }

    /// Declines the discard: back to sitting if the ask paused the sit, else back to the paused screen.
    func keepSit() {
        guard asksToDiscard else { return }
        asksToDiscard = false
        if discardPausedSit { resume() }
        discardPausedSit = false
    }

    /// Ends the sit and keeps nothing of it, as if it never began: no ring, no summary, nothing in
    /// Health. The sit kept before it can still be undone with a shake.
    func discard() {
        guard isSitting else { return }
        stopSitting(fadesOut: true)
        if let sit, let context {
            context.delete(sit)
            try? context.save()
        }
        sit = nil
        finishedSit = nil
        stage = .idle
    }

    /// Laid face down, the sit carries on in silence and haptics carry it; turned up, the sound returns.
    func faceDownChanged(_ down: Bool) {
        guard isSitting, down != isFaceDown else { return }
        isFaceDown = down
        audio?.setMuted(down)
        if down { speech?.stop() }
        // Felt either way, so the change is clear with eyes closed. Paused, the sit stays still.
        if stage == .running { if down { haptics.silenced() } else { haptics.unsilenced() } }
    }

    /// Stops the sit's clock, for an interruption. The breath picks up where it left off on resuming.
    func pause(cause: PauseCause = .you) {
        guard stage == .running, let audio, let clock = audio.clock else { return }
        elapsed = clock.elapsed
        pauses.begin(at: elapsed, cause: cause, now: wallNow)
        pauseElapsed = 0
        audio.setPaused(true)
        speech?.setPaused(true)
        remote.setPaused(true, elapsed: elapsed)
        if feelsCues { haptics.paused() }
        live.paused(elapsed: elapsed, total: liveTotal)
        stage = .paused(cause)
        save()
    }

    func resume() {
        guard case .paused = stage else { return }
        asksToDiscard = false
        discardPausedSit = false
        pauses.end(now: wallNow)
        pauseElapsed = 0
        audio?.setPaused(false)
        speech?.setPaused(false)
        remote.setPaused(false, elapsed: elapsed)
        if feelsCues { haptics.resumed() }
        if elapsed >= plan.totalDuration {
            live.overtime(elapsed: elapsed, total: plan.totalDuration)
        } else {
            live.sitting(elapsed: elapsed, total: liveTotal)
        }
        stage = .running
        save()
    }

    /// The length the Live Activity counts down to; nil for an open-ended sit, which counts up.
    var liveTotal: Double? { plan.isOpenEnded ? nil : plan.totalDuration }

    /// Ends the sit early, or an open-ended one when the meditator is done. Whatever was sat still grows a ring.
    func end() {
        finish(completed: false)
    }

    /// A headset or Lock Screen press: a return while sitting, carrying on while paused.
    func remotePress() {
        if case .paused = stage { resume() } else { markCatch() }
    }

    /// Seconds since the sit began by a clock that keeps going while paused and while the phone sleeps.
    var wallNow: Double {
        let since = ContinuousClock.now - wallStart
        return Double(since.components.seconds) + Double(since.components.attoseconds) * 1e-18
    }

    func dismissSummary() {
        // The rating after is final once the summary closes, so it goes to Health now.
        if case .finished(let summary) = stage, summary.moodAfter != nil, let sit = undoableSit {
            health.saveMoodAfter(of: sit.snapshot)
        }
        stage = .idle
    }

    /// How the meditator feels after the sit, from its summary. Tapping another step changes it.
    func rateMood(_ mood: Mood) {
        guard case .finished(var summary) = stage, summary.asksMood, let sit = undoableSit else { return }
        summary.moodAfter = mood
        sit.moodAfter = mood.rawValue
        try? context?.save()
        stage = .finished(summary)
    }

    /// Carves a word or a line into the new ring, from its summary; an empty one takes it out.
    func carve(_ note: String) {
        guard case .finished(var summary) = stage, summary.saved, let sit = undoableSit else { return }
        let note = Self.carvable(note)
        summary.note = note
        sit.note = note
        try? context?.save()
        stage = .finished(summary)
    }

    /// A carved word as it's kept: on one line, trimmed, and short enough to sit beside a ring.
    nonisolated static func carvable(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        return String(line.prefix(carvedLimit))
    }

    /// The most characters a carved word can hold.
    nonisolated static let carvedLimit = 60

    /// Removes the sit the summary is showing, as if it never began.
    func undo() {
        guard case .finished(let summary) = stage, summary.canUndo else { return }
        undoLastSit()
    }

    /// The sit a shake would undo: the last one kept since the app opened, if it's still there.
    /// Nothing can be undone while a sit is running.
    var undoableSit: Sit? {
        guard !isSitting, let finishedSit, finishedSit.modelContext != nil,
              !finishedSit.isDeleted else { return nil }
        return finishedSit
    }

    /// What a shake would offer: undoing the last sit kept, or redoing the one just undone.
    var shakeAction: ShakeAction? {
        guard !isSitting else { return nil }
        if let sit = undoableSit { return .undo(sit.snapshot) }
        return undoneSit.map(ShakeAction.redo)
    }

    /// Removes the last sit kept, as if it never began, and leaves its summary if it's showing.
    func undoLastSit() {
        guard let sit = undoableSit, let context else { return }
        undoneSit = sit.snapshot
        health.remove(sitStartedAt: sit.startedAt)
        context.delete(sit)
        try? context.save()
        finishedSit = nil
        stage = .idle
    }

    /// Forgets the sits a shake could undo or redo, after starting over, so none comes back.
    func forgetLastSit() {
        finishedSit = nil
        undoneSit = nil
    }

    /// Puts back the sit just undone, ring and all.
    func redoLastSit() {
        guard !isSitting, let undoneSit, let context else { return }
        let sit = undoneSit.makeSit()
        context.insert(sit)
        try? context.save()
        health.save(undoneSit)
        finishedSit = sit
        self.undoneSit = nil
    }
}
