import AVFoundation
import CoreAudio

/// Plays the session: the breath cues (paced modes only), as tones or a recorded breath, a chime per catch, the bells,
/// and the practice's background sound, if it has one. Between cues it's silent.
/// When `audible` is false it plays silence instead, so haptics alone carry the cues while the
/// engine still keeps the session clock and the app alive with the phone locked.
///
/// The running engine, silence included, is what keeps the app alive if the phone gets locked:
/// with the `audio` background mode, iOS doesn't suspend an app whose audio engine is playing,
/// so catches from AirPods or the Lock Screen keep arriving.
@MainActor
final class SessionAudio {
    let engine = AVAudioEngine()
    var observers: [NSObjectProtocol] = []
    private(set) var clock: AudioClock?
    /// The recorded focus names this sit plays, if any. Focuses missing one are left to `FocusSpeech`.
    private(set) var clips = FocusClips.none
    /// Whether the allowing reminder plays from a recording; without one `FocusSpeech` says it.
    private(set) var hasReminderClip = false
    /// Whether the closing wish plays from a recording; without one `FocusSpeech` says it.
    private(set) var hasWishClip = false
    /// Called when the system takes the audio away (a call, Siri) or the headphones are disconnected.
    var onDisruption: (@MainActor (PauseCause) -> Void)?
    /// Where the sounds are placed around the listener, when the sit began with headphones on.
    var environment: AVAudioEnvironmentNode?
    /// The node playing each part of the sit into `environment`, in `SitStem` order.
    var stemNodes: [AVAudioSourceNode] = []
    /// The background sound, off when there's none: a bowl is placed, and a meditation's bowls
    /// spread around, while a noise or tone isn't placed at all.
    var background = BackgroundSound.Kind.off
    var head: HeadTracker?
    /// The meditator's own music, beside the engine; nil when there's none, or the sit is silent.
    private var music: MusicPlayer?

    /// `startAt` begins the sit's clock that many seconds in, for `FastFinish`; normally 0.
    /// `voice` holds the recorded name of each focus (nil where there's none) and how loud to play them.
    /// `breath` holds one set's breathing recordings, by kind, to breathe with instead of the tones.
    /// `tones` holds the pitches the tones glide between; `breathHeard` false leaves the breath unheard,
    /// for a breath that is felt only, while everything else plays as usual.
    /// `countBells` rings a soft bell at each counted breath, when the plan counts them.
    /// `focusBells` rings a rising bell at each focus in place of the soft tone, for a practice whose
    /// moves are marked by bells rather than named.
    /// `reminder` holds the recorded allowing reminder (nil when there's none) and how loud to play it.
    /// `wish` holds the recorded closing wish the same way, said just after the close's bell.
    /// `music` plays the meditator's own file under everything else.
    /// `spatial` places the sounds around the listener when headphones are on; `followsHead` also
    /// keeps them still in the room as the head turns, with AirPods that can tell.
    func start(plan: SessionPlan, background: BackgroundSound = BackgroundSound(),
               music: SitMusic = SitMusic(),
               minuteBell: MinuteBell = .standard, returnSound: ReturnSound = .standard,
               tones: BreathTones = BreathTones(), breathHeard: Bool = true, countBells: Bool = false,
               focusBells: Bool = false,
               audible: Bool = true,
               voice: (urls: [URL?], level: Double)? = nil,
               reminder: (url: URL?, level: Double)? = nil,
               wish: (url: URL?, level: Double)? = nil,
               breath: (urls: [BreathSets.Kind: [URL]], level: Double)? = nil, startAt: Double = 0, spatial: Bool = false, followsHead: Bool = false,
               onDisruption: (@MainActor (PauseCause) -> Void)? = nil) throws {
        self.onDisruption = onDisruption
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)

        let hardwareRate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let sampleRate = hardwareRate > 0 ? hardwareRate : 48_000
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            throw CocoaError(.featureUnsupported)
        }
        let clock = AudioClock(sampleRate: sampleRate)
        let clips = audible ? voice.map { FocusClips(urls: $0.urls, sampleRate: sampleRate) } ?? .none : .none
        let reminderClip = audible ? reminder?.url.flatMap { FocusClips.decode($0, sampleRate: sampleRate) } : nil
        let wishClip = audible ? wish?.url.flatMap { FocusClips.decode($0, sampleRate: sampleRate) } : nil
        let breathClips = audible ? breath.map { breath in
            BreathClips(plan: plan,
                        recordings: BreathTake.load(breath.urls, sampleRate: sampleRate),
                        sampleRate: sampleRate, level: breath.level)
        } ?? .none : .none
        let cues = CueVoice(plan: plan, clock: clock, background: background,
                            minuteBell: minuteBell,
                            returnSound: returnSound,
                            clips: clips, voiceLevel: voice?.level ?? 0,
                            reminder: reminderClip ?? [],
                            reminderLevel: reminder?.level ?? 0,
                            wish: wishClip ?? [],
                            wishLevel: wish?.level ?? 0,
                            breathClips: breathClips,
                            tones: tones,
                            breathHeard: breathHeard,
                            countBells: countBells,
                            focusBells: focusBells,
                            audible: audible,
                            startAt: startAt)
        // A silent sit has nothing to place, and a speaker can't place anything.
        if spatial && audible && SpatialSound.headphonesConnected(session.currentRoute) {
            try placeAround(voice: cues, format: format, background: background.isOn ? background.kind : .off)
            if followsHead, let environment {
                let head = HeadTracker()
                head.start(turning: environment)
                self.head = head
            }
        } else {
            playUnplaced(cues, format: format)
        }
        engine.mainMixerNode.outputVolume = DebugAudio.level(1)
        engine.prepare()
        do {
            try engine.start()
        } catch where environment != nil {
            // Placing the sounds is never worth losing the sit over: play them as before instead.
            unplace()
            playUnplaced(cues, format: format)
            engine.prepare()
            try engine.start()
        }
        self.clock = clock
        self.clips = clips
        hasReminderClip = reminderClip != nil
        hasWishClip = wishClip != nil
        self.music = audible ? MusicPlayer(music) : nil
        self.music?.play()
        observeDisruptions()
    }

    func chime() {
        clock?.chimeRequests.add(1, ordering: .relaxed)
    }

    /// The latest return taken back: the undo sound plays and, when `cut`, the newest return's
    /// ring stops. Only cut when that return was heard, or an older one's ring would stop instead.
    func undoChime(cut: Bool) {
        if cut { clock?.cutRequests.add(1, ordering: .relaxed) }
        clock?.undoRequests.add(1, ordering: .relaxed)
    }

    /// Fades the sit to silence, or back, without touching its clock.
    func setMuted(_ muted: Bool) {
        clock?.muted.store(muted, ordering: .relaxed)
        music?.setMuted(muted)
    }

    /// Freezes or restarts the session clock. Resuming also restarts an engine the system stopped.
    func setPaused(_ paused: Bool) {
        clock?.paused.store(paused, ordering: .relaxed)
        if !paused { restart() }
        music?.setPaused(paused)
    }

    /// Fades everything out, then stops: for a sit ended before the bell.
    func fadeOutAndStop() {
        clock?.ending.store(true, ordering: .relaxed)
        stop(after: .seconds(CueVoice.endingFadeSeconds + 0.1))
    }

    /// The music fades out over `delay`, as the background sound does under the closing bell.
    func stop(after delay: Duration = .zero) {
        music?.fadeOut(over: delay / .seconds(1))
        Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            engine.stop()
            music?.stop()
            music = nil
            head?.stop()
            head = nil
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            onDisruption = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
