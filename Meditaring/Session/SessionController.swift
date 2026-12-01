import SwiftData
import SwiftUI

struct SitSummary: Equatable {
    var mode: SessionMode
    /// The whole sit, extra time included.
    var minutes: Double
    /// The part of `minutes` sat after the bell.
    var extraMinutes: Double = 0
    /// Paced breaths taken; nil for an unpaced sit.
    var breaths: Int?
    var returns: Int
    var completed: Bool
    /// False when the sit was too short to keep, so it grew no ring.
    var saved = true
    var pauses: [SitPause] = []
    /// True when the sit ended on its own after a long pause.
    var endedWhilePaused = false
    /// True when the sit carried on past the bell until the overtime limit ended it.
    var endedAtOvertimeLimit = false
    /// True when an open-ended sit lasted until `SessionPlan.openEndedLimit` ended it.
    var endedAtOpenLimit = false
    /// Whether the summary asks how the meditator feels now.
    var asksMood = false
    var moodBefore: Mood?
    var moodAfter: Mood?
    /// Whether the sit was silent, so its summary makes no sound either.
    var silent = false
    /// The word carved into the new ring, if any.
    var note = ""
    /// Whether the sit ended after dark, so its summary comes up in lamplight rather than daylight.
    var night = false

    /// A short sit that was kept can be undone, in case it began by mistake.
    var canUndo: Bool { saved && minutes * 60 < Sit.undoSeconds }
}

@MainActor
@Observable
final class SessionController {
    enum Stage: Equatable {
        /// Asking how the meditator feels before the sit begins.
        case checkingIn
        case idle, running, paused(PauseCause)
        /// The bell has rung and the sit is kept, but the screen stays dark: the meditator may still
        /// have their eyes closed. It waits for the phone to be picked up, or a tap, before the summary.
        case resting(SitSummary)
        case finished(SitSummary)
    }

    /// `@AppStorage` key for replacing every sound with haptics.
    static let hapticsOnlyKey = SitCues.hapticsOnlyKey
    /// `@AppStorage` key for carrying on past the bell until the meditator ends the sit.
    nonisolated static let keepSittingKey = "keepSittingAfterBell"
    /// `@AppStorage` key for letting a sit fall silent while the phone lies face down. On unless turned off.
    static let faceDownSilencesKey = "faceDownSilences"
    /// `@AppStorage` key for a practice's bell each minute, kept per practice.
    nonisolated static func minuteBellKey(_ mode: SessionMode) -> String { "minuteBell.\(mode.rawValue)" }
    /// `@AppStorage` key for speaking each focus as it begins, kept per practice. On unless turned off.
    nonisolated static func speaksFocusesKey(_ mode: SessionMode) -> String { "speaksFocuses.\(mode.rawValue)" }

    /// Whether a practice names its focuses aloud: on until the meditator turns it off. Only Open
    /// awareness reads this; the practices with steps choose between bells and the voice (`FocusCue`).
    nonisolated static func speaksFocuses(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: speaksFocusesKey(mode)) as? Bool ?? true
    }
    /// `@AppStorage` key for saying the practice's allowing reminder halfway through, kept per practice.
    nonisolated static func remindsToAllowKey(_ mode: SessionMode) -> String { "remindsToAllow.\(mode.rawValue)" }

    /// Whether a practice says its allowing reminder: on until the meditator turns it off, since
    /// allowing is as much the practice as noticing. Never for a practice without one.
    nonisolated static func remindsToAllow(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Bool {
        mode.allowingReminder != nil && (defaults.object(forKey: remindsToAllowKey(mode)) as? Bool ?? true)
    }
    /// `@AppStorage` key for how loud a practice's voice is, 0...1, kept per practice.
    nonisolated static func voiceVolumeKey(_ mode: SessionMode) -> String { "voiceVolume.\(mode.rawValue)" }

    nonisolated static func voiceVolume(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Double {
        defaults.object(forKey: voiceVolumeKey(mode)) as? Double ?? CueVoice.defaultVoiceVolume
    }

    private(set) var stage: Stage = .idle
    private(set) var plan = SessionPlan(minutes: 5, pattern: nil)
    private(set) var mode = SessionMode.default
    private(set) var moment = BreathMoment(phase: .settling, cycleIndex: 0, progress: 0)
    private(set) var catches = CatchLog()
    private(set) var elapsed: Double = 0
    private(set) var pauses = PauseLog()
    /// How long the open pause has lasted, by the wall clock.
    private(set) var pauseElapsed: Double = 0
    /// Whether the phone lies face down, so the sit carries on in silence and taps on the glass don't count.
    private(set) var isFaceDown = false
    /// The meditator's own reason to sit, when this sit offers it back as it settles in.
    private(set) var why: String?
    /// Whether the paused screen is asking to discard the sit, after its Discard sit button,
    /// Command-Delete or VoiceOver's Discard sit.
    private(set) var asksToDiscard = false
    /// Whether that ask paused the sit itself, so declining it carries on sitting rather than
    /// going back to the paused screen.
    private(set) var discardPausedSit = false
    var errorMessage: String?

    var catchCount: Int { catches.offsets.count }
    /// Seconds sat so far after the bell; 0 until it rings, and for sits that end at it.
    var extraSeconds: Double { plan.extraSeconds(sitSeconds: plan.sitSeconds(elapsed: elapsed)) }
    var isPresented: Bool { stage != .idle }

    /// Whether the summary is up, the sit over.
    var isFinished: Bool {
        if case .finished = stage { true } else { false }
    }

    /// Whether a sit is under way, running or paused.
    var isSitting: Bool {
        switch stage {
        case .running, .paused: true
        case .idle, .checkingIn, .resting, .finished: false
        }
    }

    /// Whether the sit is over and the screen is waiting, dark, for the eyes to open.
    var isResting: Bool {
        if case .resting = stage { true } else { false }
    }

    @ObservationIgnored private var audio: SessionAudio?
    @ObservationIgnored private let remote = RemoteCatchInput()
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var sit: Sit?
    /// The sit that last finished and was kept, until the next one begins. Shaking undoes it.
    @ObservationIgnored private var finishedSit: Sit?
    /// The sit last undone, until the next one begins. Shaking redoes it.
    @ObservationIgnored private var undoneSit: SitSnapshot?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var lastSaved = ContinuousClock.now
    /// When the sit began, for timing pauses: the audio clock stands still during them.
    @ObservationIgnored private var wallStart = ContinuousClock.now
    /// Whether the running sit is silent, so a return is felt as a tap instead of heard as a chime.
    @ObservationIgnored private var hapticsOnly = false
    /// Whether the running sit plays sound with no haptics under it.
    @ObservationIgnored private var soundOnly = false
    /// Whether the running sit's breath is felt only: no tone or recording, a tap at each step,
    /// even when the sit otherwise plays sound only.
    @ObservationIgnored private var feelsBreath = false
    /// Whether the running sit rings a bell at each counted breath, if it counts them.
    @ObservationIgnored private var countBells = true
    /// Whether the running sit taps its counts even while their bells are heard.
    @ObservationIgnored private var countTaps = true
    /// What a return sounds like in the running sit; a vibration is felt even when the sit isn't silent.
    @ObservationIgnored private var returnSound = ReturnSound.standard
    /// Whether the latest return rang its sound, so taking it back stops that ring and no older one.
    @ObservationIgnored private var lastReturnChimed = false
    @ObservationIgnored private let haptics = SessionHaptics()
    @ObservationIgnored private let faceDown = FaceDownWatcher()
    @ObservationIgnored private let pickUp = PickUpWatcher()
    /// Whether nothing is heard right now: a silent sit, or a phone lying face down.
    private var silenced: Bool { hapticsOnly || isFaceDown }
    /// Whether the breath and pause taps are felt: always, unless the sit is sound only and the
    /// sound can be heard. Face down, the haptics take over even then, since nothing else is left.
    private var feelsCues: Bool { !soundOnly || silenced }
    /// Says what has no recording aloud, a focus's name or the allowing reminder; nil when nothing needs it.
    @ObservationIgnored private var speech: FocusSpeech?
    /// Whether this sit names its focuses, apart from `speech`, which may be there for the reminder alone.
    @ObservationIgnored private var namesFocuses = false
    /// What the voice says for each focus, in the order this sit takes them: a scan from the head
    /// says the parts from the head down.
    @ObservationIgnored private var focusWords: [String] = []
    /// Whether this sit's voice says the closing wish as its close begins.
    @ObservationIgnored private var saysWish = false
    /// Starts the sit once the meditator has said how they feel, or skipped it.
    @ObservationIgnored private var pendingBegin: ((Mood?) -> Void)?
    /// Whether this sit asks how the meditator feels, before and after.
    @ObservationIgnored private var ratesMood = false
    #if DEBUG
    @ObservationIgnored private var debugReturns: Task<Void, Never>?
    #endif
    @ObservationIgnored private let health = HealthSync.shared
    @ObservationIgnored private let live = SitLiveActivity()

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
               breathTones: BreathTones = BreathTones(),
               counting: BreathCounting = BreathCounting(),
               background: BackgroundSound = BackgroundSound(), spatial: Bool = false, followsHead: Bool = false,
               moodBefore: Mood? = nil, why: String? = nil,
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
                               closeSeconds: mettaClose.isOn && mode.offersMettaClose ? Double(mettaClose.minutes * 60) : 0)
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
            try audio.start(plan: plan, background: background, minuteBell: minuteBell, returnSound: returnSound,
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
    private func faceDownChanged(_ down: Bool) {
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
    private var liveTotal: Double? { plan.isOpenEnded ? nil : plan.totalDuration }

    /// Ends the sit early, or an open-ended one when the meditator is done. Whatever was sat still grows a ring.
    func end() {
        finish(completed: false)
    }

    /// A headset or Lock Screen press: a return while sitting, carrying on while paused.
    private func remotePress() {
        if case .paused = stage { resume() } else { markCatch() }
    }

    /// Seconds since the sit began by a clock that keeps going while paused and while the phone sleeps.
    private var wallNow: Double {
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

    private func tick() {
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

    private func finish(completed: Bool, endedWhilePaused: Bool = false, endedAtOvertimeLimit: Bool = false) {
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

        let breaths = plan.pattern == nil ? nil : (completed ? plan.cycles : moment.cycleIndex)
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
    private func stopSitting(fadesOut: Bool, closingTaps: Bool = false) {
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

    /// The recordings this sit's voice reads from: one set for the whole sit, another than last time.
    /// `focuses` asks for the focus names, by their index among the practice's, in the order the sit
    /// says them; `reminder` for the allowing reminder, `wish` for the closing wish. Nil when none is wanted.
    private func voiceClips(for mode: SessionMode, focuses: [Int], reminder: Bool, wish: Bool,
                            volume: Double) -> (focuses: [URL?], reminder: URL?, wish: URL?, level: Double)? {
        let clipNames = mode.focusClipNames
        let names = focuses.compactMap { clipNames.indices.contains($0) ? clipNames[$0] : nil }
        let reminderName = reminder ? mode.allowingReminderClipName : nil
        let wishName = wish ? MettaClose.clipName : nil
        let needed = names + [reminderName, wishName].compactMap { $0 }
        guard !needed.isEmpty else { return nil }
        let defaults = UserDefaults.standard
        var random = SystemRandomNumberGenerator()
        let choice = VoiceSets().choose(for: needed, avoiding: defaults.string(forKey: VoiceSets.lastSetKey(mode)),
                                        using: &random)
        if let set = choice.set { defaults.set(set, forKey: VoiceSets.lastSetKey(mode)) }
        let urls = zip(choice.sources, needed).map { set, line in set.flatMap { VoiceSets.url(set: $0, line: line) } }
        let reminderURL = reminderName == nil ? nil : urls[names.count]
        let wishURL = wishName == nil ? nil : urls[urls.count - 1]
        return (Array(urls.prefix(names.count)), reminderURL, wishURL, CueVoice.voiceLevel(volume: volume))
    }

    /// The set this sit breathes with: one for the whole sit, another than last time. Nil when the
    /// app has none, and the tones play as usual.
    private func breathRecordings(for mode: SessionMode, plan: SessionPlan,
                                  volume: Double) -> (urls: [BreathSets.Kind: [URL]], level: Double)? {
        let defaults = UserDefaults.standard
        var random = SystemRandomNumberGenerator()
        let sets = BreathSets.bundled
        let needsTopUp = plan.pattern?.steps.contains { $0.phase == .topUp } ?? false
        guard let set = sets.choose(needsTopUp: needsTopUp, avoiding: defaults.string(forKey: BreathSets.lastSetKey(mode)),
                                    using: &random) else { return nil }
        defaults.set(set, forKey: BreathSets.lastSetKey(mode))
        return (sets.urls(set: set), BreathSound.level(volume: volume))
    }

    private func speakFocus() {
        let words = focusWords
        guard namesFocuses, let speech, !isFaceDown, words.indices.contains(moment.focus), audio?.clips.clip(for: moment.focus) == nil
        else { return }
        speech.speak(words[moment.focus])
    }

    /// The closing wish in the synthesized voice, when it has no recording.
    private func speakWish() {
        guard saysWish, let speech, !isFaceDown, audio?.hasWishClip == false else { return }
        speech.speak(MettaClose.wish, delay: MettaClose.wishDelay)
    }

    /// The allowing reminder in the synthesized voice, when it has no recording.
    private func speakReminder() {
        guard let speech, !isFaceDown, audio?.hasReminderClip == false, let words = mode.allowingReminder else { return }
        speech.speak(words, delay: 0)
    }

    /// Also runs while paused, so a sit killed mid-pause keeps that pause, close to its length.
    private func save() {
        guard let sit, let context else { return }
        pauses.update(now: wallNow)
        sit.sitSeconds = plan.sitSeconds(elapsed: elapsed)
        sit.extraSeconds = plan.extraSeconds(sitSeconds: sit.sitSeconds)
        // Once the bell has rung the sit was sat in full, so it stays complete if the app is killed.
        // An open-ended sit is complete as soon as it's long enough to keep: it has no bell to reach.
        if elapsed >= plan.totalDuration || (plan.isOpenEnded && sit.sitSeconds >= Sit.minimumSeconds) {
            sit.completed = true
        }
        sit.catchOffsets = catches.offsets
        sit.pauses = pauses.pauses
        try? context.save()
        lastSaved = .now
    }
}

#if DEBUG
/// Sits a scripted sit without a finger on the glass, for staging screenshots and checking the
/// summary: MEDITARING_DEBUG_SIT="mood=1,12:return,25:return,open" answers the check-in with that
/// Mood (-3 to 3), marks a return at each time (seconds after the sit begins, each one after the
/// last), and opens the summary a moment after the bell instead of waiting for the phone to be
/// picked up. "8:discard" asks to discard the sit 8 seconds in, as Command-Delete would.
/// Pair it with MEDITARING_DEBUG_BEGIN to start the sit.
enum DebugSit {
    private static var items: [Substring] {
        (ProcessInfo.processInfo.environment["MEDITARING_DEBUG_SIT"] ?? "").split(separator: ",")
    }

    static var checkIn: Mood? {
        items.lazy.compactMap { item -> Mood? in
            guard item.hasPrefix("mood=") else { return nil }
            return Int(item.dropFirst(5)).flatMap(Mood.init(rawValue:))
        }.first
    }

    /// The wait before each return, from the one before.
    static var returns: [Double] {
        let times = items.compactMap { item -> Double? in
            let parts = item.split(separator: ":")
            guard parts.count == 2, parts[1] == "return" else { return nil }
            return Double(parts[0])
        }.sorted()
        return zip(times, [0] + times).map { $0 - $1 }
    }

    static var opensSummary: Bool { items.contains("open") }

    /// Seconds after the sit begins to ask to discard it, if the script says so.
    static var discardAt: Double? {
        items.lazy.compactMap { item -> Double? in
            let parts = item.split(separator: ":")
            guard parts.count == 2, parts[1] == "discard" else { return nil }
            return Double(parts[0])
        }.first
    }
}
#endif
