import SwiftData
import SwiftUI

extension SessionController {
    /// Asks how the meditator feels, then calls `begin` with the answer (nil when skipped).
    func checkIn(then begin: @escaping (Mood?) -> Void) {
        guard stage == .idle else { return }
        pendingBegin = begin
        stage = .checkingIn
        #if DEBUG
        if let mood = DebugSit.checkIn { checkedIn(mood) }
        #endif
    }

    /// The rating before the sit, or nil to skip it. Either way the sit begins.
    func checkedIn(_ mood: Mood?) {
        guard stage == .checkingIn, let begin = pendingBegin else { return }
        pendingBegin = nil
        stage = .idle
        begin(mood)
        // The sit asks again afterwards, unless it couldn't start.
        if stage == .running { ratesMood = true }
    }

    /// Closes the check-in without sitting.
    func cancelCheckIn() {
        guard stage == .checkingIn else { return }
        pendingBegin = nil
        stage = .idle
    }

    /// Nil `minutes` begins an open-ended sit, which lasts until the meditator ends it.
    func begin(mode: SessionMode, box: BoxTiming, sigh: SighTiming = SighTiming(), minutes: Int?,
               hapticsOnly: Bool = false, soundOnly: Bool = false,
               keepSitting: Bool = false, faceDownSilences: Bool = true, minuteBells: Bool = false, minuteBell: MinuteBell = .standard,
               returnSound: ReturnSound = .standard,
               speaksFocuses: Bool = true, focusCue: FocusCue = .default, focusParts: Int = FocusParts.standard,
               scanPattern: ScanPattern = .default, sweepMinutes: Int = SweepMinutes.standard,
               mettaClose: MettaClose = MettaClose(),
               remindsToAllow: Bool = false,
               voiceVolume: Double = CueVoice.defaultVoiceVolume,
               breathSound: BreathSound = .tones, breathVolume: Double = BreathSound.defaultVolume,
               breathTones: BreathTones = BreathTones(), guidedStart: GuidedStart = GuidedStart(),
               counting: BreathCounting = BreathCounting(),
               background: BackgroundSound = BackgroundSound(), music: SitMusic = SitMusic(), spatial: Bool = false, followsHead: Bool = false,
               moodBefore: Mood? = nil, why: String? = nil, ownWords: String? = nil,
               context: ModelContext) {
        guard stage == .idle else { return }
        // Choices synced from an iPhone that this device can't carry out: with no haptics, a sit
        // plays its sounds and a return its chime. Nor does it go silent face down, since nothing
        // would carry the breath on.
        let hapticsOnly = hapticsOnly && Hardware.hasHaptics
        let returnSound = ReturnSound.playable(returnSound)
        let faceDownSilences = faceDownSilences && Hardware.hasHaptics
        // Only Body scan has a pattern. Its sweeps are marked by bells at the turns, whatever its cue.
        let scan = mode.choosesParts ? scanPattern : .default
        let sweeps = scan == .sweeps
        let plan = SessionPlan(minutes: minutes, pattern: mode.pattern(box: box, sigh: sigh),
                               focuses: mode.focusCount(cue: sweeps ? .bells : focusCue, parts: focusParts), continuesAfterBell: keepSitting, minuteBells: minuteBells,
                               reminder: remindsToAllow && mode.allowingReminder != nil && !hapticsOnly,
                               countSeconds: mode.countsBreaths && counting.isOn ? Double(counting.seconds) : nil,
                               sweepSeconds: sweeps ? Double(SweepMinutes.clamped(sweepMinutes) * 60) : nil,
                               focusesFall: scan == .down,
                               closeSeconds: mettaClose.isOn && mode.offersMettaClose ? Double(mettaClose.minutes * 60) : 0,
                               guideSeconds: guidedStart.minutes.map { Double($0 * 60) })
        // A practice with steps names them only when the voice marks them, rather than bells.
        let focusBells = mode.hasSteps && (focusCue == .bells || sweeps)
        let namesFocuses = (mode.hasSteps ? focusCue == .voice && !sweeps : speaksFocuses) && !hapticsOnly && !mode.focuses.isEmpty
        let order = mode.focusOrder(count: plan.focuses, falling: plan.focusesFall)
        let saysWish = plan.closeStart != nil && mettaClose.speaks && !hapticsOnly
        let voice = voiceClips(for: mode, focuses: namesFocuses ? order : [], reminder: plan.reminderAt != nil,
                               wish: saysWish, volume: voiceVolume)
        let startAt = FastFinish.startAt(minutes: minutes, plan: plan)
        let audio = SessionAudio()
        do {
            try audio.start(plan: plan, background: background, music: music, minuteBell: minuteBell, returnSound: returnSound,
                            tones: breathTones,
                            breathHeard: breathSound.isHeard,
                            countBells: counting.bells,
                            focusBells: focusBells,
                            audible: !hapticsOnly,
                            voice: namesFocuses ? voice.map { ($0.focuses, $0.level) } : nil,
                            reminder: plan.reminderAt != nil ? voice.map { ($0.reminder, $0.level) } : nil,
                            wish: saysWish ? voice.map { ($0.wish, $0.level) } : nil,
                            breath: breathSound == .human && !hapticsOnly && plan.pattern != nil
                                ? breathRecordings(for: mode, plan: plan, volume: breathVolume) : nil,
                            startAt: startAt, spatial: spatial, followsHead: followsHead) { [weak self] cause in
                self?.pause(cause: cause)
            }
        } catch {
            errorMessage = String(localized: "Couldn't start the session audio: \(error.localizedDescription)", comment: "Home, the 'Something went wrong' alert: the sit's sound couldn't start; the system's own description of the error follows")
            return
        }

        // An open-ended sit planned no length, so it records none: only what was sat.
        let sit = Sit(startedAt: .now, plannedSeconds: plan.isOpenEnded ? 0 : plan.totalDuration, mode: mode,
                      timing: mode.timing(box: box, sigh: sigh))
        sit.moodBefore = moodBefore?.rawValue
        context.insert(sit)
        try? context.save()

        finishedSit = nil
        undoneSit = nil
        ratesMood = false
        self.plan = plan
        self.mode = mode
        self.why = why
        self.ownWords = ownWords
        self.audio = audio
        self.sit = sit
        self.context = context
        self.hapticsOnly = hapticsOnly
        self.soundOnly = soundOnly && !hapticsOnly
        feelsBreath = breathSound == .haptics && plan.pattern != nil
        countBells = counting.bells
        countTaps = counting.taps
        self.returnSound = returnSound
        // Recordings play from the audio itself; the synthesized voice only fills in for missing ones.
        self.namesFocuses = namesFocuses
        let spoken = mode.spokenFocuses
        focusWords = order.map { spoken.indices.contains($0) ? spoken[$0] : "" }
        self.saysWish = saysWish
        speech = (namesFocuses && !audio.clips.isComplete) || (plan.reminderAt != nil && !audio.hasReminderClip)
            || (saysWish && !audio.hasWishClip)
            ? FocusSpeech(volume: voiceVolume) : nil
        catches = CatchLog()
        lastReturnChimed = false
        pauses = PauseLog()
        pauseElapsed = 0
        elapsed = startAt
        wallStart = .now
        lastSaved = .now
        moment = plan.moment(at: startAt)
        haptics.start()
        isFaceDown = false
        // A silent sit has nothing to silence.
        if faceDownSilences && !hapticsOnly {
            faceDown.start { [weak self] down in self?.faceDownChanged(down) }
        }

        // Keep the screen from auto-locking so a tap anywhere always lands.
        UIApplication.shared.isIdleTimerDisabled = true
        remote.activate(duration: plan.isOpenEnded ? nil : plan.totalDuration) { [weak self] in self?.remotePress() }
        if startAt > 0 { remote.setPaused(false, elapsed: startAt) }
        live.start(practice: mode.title, symbol: mode.symbol, elapsed: startAt, total: liveTotal)
        stage = .running
        #if DEBUG
        debugReturns = Task { [weak self] in
            for at in DebugSit.returns {
                try? await Task.sleep(for: .seconds(at))
                self?.markCatch()
            }
        }
        if let at = DebugSit.discardAt {
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(at))
                self?.askToDiscard()
            }
        }
        #endif

        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick()
            }
        }
    }
}
