import AVFoundation
import CoreAudio
import Synchronization

/// The bridge between the main actor and the audio render thread. Only atomics cross it.
final class AudioClock: Sendable {
    let sampleRate: Double
    let framesRendered = Atomic<Int>(0)
    let chimeRequests = Atomic<Int>(0)
    /// Each one plays the sound of a return taken back.
    let undoRequests = Atomic<Int>(0)
    /// Each one stops the newest return's ring, quickly, as that return is taken back.
    let cutRequests = Atomic<Int>(0)
    /// While set, the voice fades to silence and stops counting frames, so the sit's time stands still.
    let paused = Atomic<Bool>(false)
    /// Set once the sit has ended early: everything fades out gently before the engine stops.
    let ending = Atomic<Bool>(false)
    /// While set, the sit carries on in silence: everything fades out but keeps playing underneath,
    /// and the clock keeps counting, so the sound comes back mid-breath. For a phone laid face down.
    let muted = Atomic<Bool>(false)

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    /// Seconds of session audio actually played. This is the session's source of truth for time,
    /// so the session naturally pauses while audio is interrupted (a phone call, Siri).
    var elapsed: Double {
        Double(framesRendered.load(ordering: .relaxed)) / sampleRate
    }
}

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
    private let engine = AVAudioEngine()
    private var observers: [NSObjectProtocol] = []
    private(set) var clock: AudioClock?
    /// The recorded focus names this sit plays, if any. Focuses missing one are left to `FocusSpeech`.
    private(set) var clips = FocusClips.none
    /// Whether the allowing reminder plays from a recording; without one `FocusSpeech` says it.
    private(set) var hasReminderClip = false
    /// Whether the closing wish plays from a recording; without one `FocusSpeech` says it.
    private(set) var hasWishClip = false
    /// Called when the system takes the audio away (a call, Siri) or the headphones are disconnected.
    private var onDisruption: (@MainActor (PauseCause) -> Void)?
    /// Where the sounds are placed around the listener, when the sit began with headphones on.
    private var environment: AVAudioEnvironmentNode?
    /// The node playing each part of the sit into `environment`, in `SitStem` order.
    private var stemNodes: [AVAudioSourceNode] = []
    /// The background sound, off when there's none: a bowl is placed, and a meditation's bowls
    /// spread around, while a noise or tone isn't placed at all.
    private var background = BackgroundSound.Kind.off
    private var head: HeadTracker?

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
    /// `spatial` places the sounds around the listener when headphones are on; `followsHead` also
    /// keeps them still in the room as the head turns, with AirPods that can tell.
    func start(plan: SessionPlan, background: BackgroundSound = BackgroundSound(),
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
    }

    /// Freezes or restarts the session clock. Resuming also restarts an engine the system stopped.
    func setPaused(_ paused: Bool) {
        clock?.paused.store(paused, ordering: .relaxed)
        if !paused { restart() }
    }

    /// Fades everything out, then stops: for a sit ended before the bell.
    func fadeOutAndStop() {
        clock?.ending.store(true, ordering: .relaxed)
        stop(after: .seconds(CueVoice.endingFadeSeconds + 0.1))
    }

    func stop(after delay: Duration = .zero) {
        Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            engine.stop()
            head?.stop()
            head = nil
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            onDisruption = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    /// Built outside the main actor so the render block isn't main-actor isolated:
    /// it runs on the real-time audio thread.
    private nonisolated static func makeSourceNode(format: AVAudioFormat, voice: CueVoice) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            voice.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }

    /// The whole sit from one node, as one mono mix: on a speaker, or silent.
    private func playUnplaced(_ cues: CueVoice, format: AVAudioFormat) {
        let node = Self.makeSourceNode(format: format, voice: cues)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        DebugSoundtrack.record(node)
    }

    /// Takes the placed parts out again.
    private func unplace() {
        head?.stop()
        head = nil
        stemNodes.forEach(engine.detach)
        stemNodes = []
        if let environment { engine.detach(environment) }
        environment = nil
    }

    /// One node per part of the sit, each placed around the listener in an environment that
    /// renders them for headphones, with a little of a room's reverb for the bells.
    private func placeAround(voice: CueVoice, format: AVAudioFormat, background: BackgroundSound.Kind) throws {
        guard let stereo = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2) else {
            throw CocoaError(.featureUnsupported)
        }
        let environment = AVAudioEnvironmentNode()
        environment.reverbParameters.enable = true
        environment.reverbParameters.loadFactoryReverbPreset(.mediumRoom)
        environment.reverbParameters.level = -6
        // Every part is placed at the same distance, the reference one, so none is quieter for it.
        environment.distanceAttenuationParameters.referenceDistance = 1
        environment.distanceAttenuationParameters.rolloffFactor = 0
        engine.attach(environment)
        engine.connect(environment, to: engine.mainMixerNode, format: stereo)
        let splitter = StemSplitter(voice: voice)
        stemNodes = SitStem.allCases.map { stem in
            let node = Self.makeStemNode(format: format, splitter: splitter, stem: stem)
            engine.attach(node)
            engine.connect(node, to: environment, format: format)
            node.position = SpatialSound.position(stem, background: background)
            node.reverbBlend = SpatialSound.reverbBlend(stem)
            return node
        }
        self.environment = environment
        self.background = background
        renderForRoute()
    }

    /// Places the parts for headphones, or plays them unplaced on a speaker, as the route is now:
    /// headphones may be taken off, or put on, partway through.
    private func renderForRoute() {
        guard environment != nil else { return }
        let placed = SpatialSound.headphonesConnected()
        for (stem, node) in zip(SitStem.allCases, stemNodes) {
            node.renderingAlgorithm = .HRTFHQ
            node.sourceMode = placed && SpatialSound.isPlaced(stem, background: background) ? .pointSource : .bypass
            node.reverbBlend = placed ? SpatialSound.reverbBlend(stem) : 0
        }
    }

    private nonisolated static func makeStemNode(format: AVAudioFormat, splitter: StemSplitter, stem: SitStem) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let out = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            splitter.pull(stem, frameCount: Int(frameCount), into: out)
            return noErr
        }
    }

    private func observeDisruptions() {
        let center = NotificationCenter.default
        // The system stops the engine for interruptions and route changes (AirPods removed);
        // restarting resumes from the same sample clock. Both also pause the sit, so the
        // meditator chooses when to carry on, and the interruption is recorded.
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                            object: nil, queue: .main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                switch type {
                case AVAudioSession.InterruptionType.began.rawValue:
                    // Since iOS 16 the system no longer sends stale "app was suspended" notices,
                    // so every one that begins is a real interruption.
                    self?.onDisruption?(.interruption)
                case AVAudioSession.InterruptionType.ended.rawValue:
                    self?.restart()
                default:
                    break
                }
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                            object: nil, queue: .main) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            MainActor.assumeIsolated {
                self?.renderForRoute()
                guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                self?.onDisruption?(.headphones)
            }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange,
                                            object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        })
    }

    private func restart() {
        guard !engine.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
    }
}

/// Synthesizes every sample from the plan and the frame count. Its mutable state is touched
/// only by the render thread, which is what makes the unchecked conformance sound.
final class CueVoice: @unchecked Sendable {
    private let plan: SessionPlan
    private let clock: AudioClock
    private let sampleRate: Double
    private let audible: Bool
    private var noise: NoiseGenerator?
    private let noiseAmplitude: Double
    /// The background sound's own level, 0...1. It rises slowly from silence when the sit begins
    /// and again after each pause, so it never starts abruptly.
    private var noiseLevel = 0.0
    private let noiseStep: Double
    /// Seconds into the sit when the background sound starts falling silent for good, if it does.
    private let noiseStops: Double?
    /// When it's gone: no samples are made after that.
    private let noiseGone: Double
    private var noiseFallingSilent = false
    private let clips: FocusClips
    private let voiceLevel: Double
    /// The recorded allowing reminder, played at `plan.reminderAt`; empty for none.
    private let reminder: [Float]
    private let reminderLevel: Double
    /// The recorded closing wish, played just after the close's bell; empty for none.
    private let wish: [Float]
    private let wishLevel: Double
    /// A person breathing in place of the tones, when the practice chose it and has recordings.
    private let breathClips: BreathClips
    /// The pitches the breath tones glide between, and the sound they glide as.
    private let tones: BreathTones
    /// The tones' sounds besides the wave.
    private var timbres: BreathTimbres
    /// Whether the breath is heard at all; false when the practice's breath is felt only.
    private let breathHeard: Bool
    /// Whether a soft bell rings at each counted breath; false when the sit doesn't count them.
    private let countBells: Bool
    /// How long each count's bell rings, by 60 dB.
    private let countRing: Double
    /// Whether each focus is marked by a rising bell rather than the soft tone that comes before a name.
    private let focusBells: Bool
    /// The minute bell, rendered once: empty when minute bells are off or the sit is silent.
    private let minuteBellSamples: [Float]
    /// The return sound, rendered once: empty when the sit is silent.
    private let returnSamples: [Float]
    /// The sound of a return taken back, rendered once: empty when the sit is silent, or when
    /// returns are only felt, since then the undo is felt too.
    private let undoSamples: [Float]

    private var frame = 0
    private var breathPhase = 0.0
    private var lastChimeRequest = 0
    /// Where each return still ringing began, oldest first. Returns close together ring over each
    /// other rather than cut each other off; reserved up front, so the render thread never allocates.
    private var chimeStarts: [Int] = []
    /// Beside each of `chimeStarts`, the frame its ring was cut at, as its return was taken back;
    /// `Int.max` while it rings on as struck.
    private var chimeCuts: [Int] = []
    private var lastUndoRequest = 0
    private var lastCutRequest = 0
    /// Where the undo sound began, while it plays.
    private var undoStart: Int?
    /// Output level, ramped so pausing and resuming fade rather than click.
    private var gain = 1.0
    private let gainStep: Double
    /// `cutSeconds` in frames.
    private let cutFrames: Int
    /// Output level for muting, apart from `gain`: muted time is still sit time.
    private var muteGain = 1.0
    private let muteStep: Double
    /// For tests only: the frame a minute bell is struck at, in place of the one the plan chooses.
    /// Nil, as in every sit, leaves the choice to `SessionPlan.minuteBell(at:)`.
    private var minuteBellStrike: Int?
    #if DEBUG
    /// For tests only: the loudest the mono mix got before it was clamped to -1...1.
    private(set) var loudestMix = 0.0
    #endif

    /// For tests only: how many returns are ringing right now.
    var ringingReturnCount: Int { chimeStarts.count }

    init(plan: SessionPlan, clock: AudioClock, background: BackgroundSound = BackgroundSound(),
         minuteBell: MinuteBell = .standard, returnSound: ReturnSound = .standard, clips: FocusClips = .none, voiceLevel: Double = CueVoice.voiceLevel(volume: CueVoice.defaultVoiceVolume),
         reminder: [Float] = [], reminderLevel: Double = 0,
         wish: [Float] = [], wishLevel: Double = 0,
         breathClips: BreathClips = .none, tones: BreathTones = BreathTones(), breathHeard: Bool = true,
         countBells: Bool = false, focusBells: Bool = false,
         audible: Bool = true, startAt: Double = 0, backgroundSeed: UInt64 = .random(in: .min ... .max)) {
        self.plan = plan
        self.breathHeard = breathHeard
        self.countBells = countBells && plan.countSeconds != nil
        countRing = CountBell.ringSeconds(pace: plan.countSeconds ?? 0)
        self.focusBells = focusBells && plan.focuses > 0
        self.reminder = reminder
        self.reminderLevel = reminderLevel
        self.wish = wish
        self.wishLevel = wishLevel
        self.tones = tones
        timbres = BreathTimbres(sampleRate: clock.sampleRate)
        self.clips = clips
        self.breathClips = breathClips
        self.voiceLevel = voiceLevel
        self.clock = clock
        self.audible = audible
        sampleRate = clock.sampleRate
        minuteBellSamples = plan.minuteBells && audible ? minuteBell.samples(sampleRate: clock.sampleRate) : []
        returnSamples = audible ? returnSound.samples(sampleRate: clock.sampleRate) : []
        undoSamples = audible && returnSound.isHeard ? UndoSound.samples(sampleRate: clock.sampleRate) : []
        chimeStarts.reserveCapacity(Self.ringingReturns)
        chimeCuts.reserveCapacity(Self.ringingReturns)
        cutFrames = max(1, Int(Self.cutSeconds * clock.sampleRate))
        gainStep = 1 / (Self.fadeSeconds * clock.sampleRate)
        muteStep = 1 / (Self.muteFadeSeconds * clock.sampleRate)
        noise = background.isOn ? NoiseGenerator(kind: background.kind, sampleRate: clock.sampleRate,
                                                 seed: backgroundSeed,
                                                 firstStrike: Self.noiseFadeSeconds + 0.5) : nil
        noiseAmplitude = background.amplitude
        noiseStep = 1 / (Self.noiseFadeSeconds * clock.sampleRate)
        noiseStops = background.fadeAfter.map { Double($0) * 60 }
        noiseGone = (noiseStops ?? .infinity) + (noise?.ringOutSeconds ?? Self.noiseFadeAwaySeconds)
        if startAt > 0 {
            // Joining partway through: fade in rather than start at full level.
            frame = Int(startAt * clock.sampleRate)
            gain = 0
            clock.framesRendered.store(frame, ordering: .relaxed)
        }
    }

    /// For tests only: rings the minute bell's ordinary samples from `minuteBellStrike` (a frame),
    /// wherever the plan would have placed or left it out, so sounds the plan keeps apart can be
    /// rendered together. Every sit is made with the initializer above, which never sets it.
    convenience init(plan: SessionPlan, clock: AudioClock, background: BackgroundSound,
                     minuteBell: MinuteBell, returnSound: ReturnSound, startAt: Double,
                     backgroundSeed: UInt64, minuteBellStrike: Int) {
        self.init(plan: plan, clock: clock, background: background, minuteBell: minuteBell,
                  returnSound: returnSound, startAt: startAt, backgroundSeed: backgroundSeed)
        self.minuteBellStrike = minuteBellStrike
    }

    /// Short, so a pause adds almost nothing to the sit's time while fading out.
    static let fadeSeconds = 0.25
    /// How long the background sound takes to swell in, at the start and after a pause.
    static let noiseFadeSeconds = 4.0
    /// How long the sound takes to fade away when the phone is laid face down, and to come back.
    static let muteFadeSeconds = 1.0
    /// How long a sit ended early takes to fall silent.
    static let endingFadeSeconds = 1.5
    /// How quickly a return taken back stops ringing: soon enough to be heard as stopped, slow
    /// enough not to click.
    static let cutSeconds = 0.25
    /// How many returns may ring at once. One more lets the oldest go, by then mostly faded:
    /// even the longest sound has fallen by about 30 dB after a third of its length.
    static let ringingReturns = 8
    /// How long the background sound takes to fade away under the closing bell.
    static let noiseTailSeconds = 6.0
    /// How long the background sound takes to fade away when set to stop partway through.
    /// Slow enough that the silence seems to arrive on its own. Struck bowls ring out instead.
    static let noiseFadeAwaySeconds = 30.0

    /// The sit as one mono mix, the same in every channel.
    func render(frameCount: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        renderStems(frameCount: frameCount) { i, stems, level in
            let mix = stems.sum * level
            #if DEBUG
            loudestMix = max(loudestMix, abs(mix))
            #endif
            let sample = Float(max(-1, min(1, mix)))
            for buffer in buffers {
                buffer.mData?.assumingMemoryBound(to: Float.self)[i] = sample
            }
        }
    }

    /// The sit split into its parts, one buffer per `SitStem`, in order, so each can be placed
    /// around the listener. Summed, they make what `render(frameCount:into:)` plays.
    func render(frameCount: Int, stems buffers: [UnsafeMutablePointer<Float>]) {
        renderStems(frameCount: frameCount) { i, stems, level in
            for stem in SitStem.allCases {
                buffers[stem.rawValue][i] = Float(max(-1, min(1, stems[stem] * level)))
            }
        }
    }

    /// Works out every frame, calling `write` with its parts and the level to play them at.
    /// The clock moves on here, once for every frame played, however the frames are then laid out.
    private func renderStems(frameCount: Int, _ write: (Int, Stems, Double) -> Void) {
        let ending = clock.ending.load(ordering: .relaxed)
        let paused = clock.paused.load(ordering: .relaxed) || ending
        if paused && (gain == 0 || !audible) {
            // Silence that doesn't advance the clock: paused time isn't sit time.
            gain = 0
            for i in 0..<frameCount { write(i, Stems(), 0) }
            return
        }
        guard audible else {
            // Silence still advances the clock: time is counted in frames played.
            for i in 0..<frameCount { write(i, Stems(), 0) }
            frame += frameCount
            clock.framesRendered.store(frame, ordering: .relaxed)
            return
        }
        let requests = clock.chimeRequests.load(ordering: .relaxed)
        if requests != lastChimeRequest {
            lastChimeRequest = requests
            if chimeStarts.count == Self.ringingReturns {
                chimeStarts.removeFirst()
                chimeCuts.removeFirst()
            }
            chimeStarts.append(frame)
            chimeCuts.append(.max)
        }
        let cuts = clock.cutRequests.load(ordering: .relaxed)
        if cuts != lastCutRequest {
            lastCutRequest = cuts
            // The newest ring is the latest return's: older ones are struck earlier and, the same
            // length, end first. If it has already rung out, there's nothing left to stop.
            if let last = chimeCuts.indices.last, chimeCuts[last] == .max { chimeCuts[last] = frame }
        }
        let undos = clock.undoRequests.load(ordering: .relaxed)
        if undos != lastUndoRequest {
            lastUndoRequest = undos
            undoStart = frame
        }
        let muted = clock.muted.load(ordering: .relaxed)
        for i in 0..<frameCount {
            muteGain = muted ? max(0, muteGain - muteStep) : min(1, muteGain + muteStep)
            gain = paused ? max(0, gain - (ending ? gainStep * Self.fadeSeconds / Self.endingFadeSeconds : gainStep))
                : min(1, gain + gainStep)
            if gain > 0 {
                write(i, nextStems(), gain * Self.ease(muteGain))
                frame += 1
            } else {
                write(i, Stems(), 0)
            }
        }
        clock.framesRendered.store(frame, ordering: .relaxed)
    }

    /// One frame of each part of the sit.
    struct Stems {
        var breath = 0.0, voice = 0.0, bells = 0.0, returns = 0.0, background = 0.0
        /// A bowl meditation's bowls on the left and the right; its middle ones are in `background`.
        var bowlsLeft = 0.0, bowlsRight = 0.0

        var sum: Double { breath + voice + bells + returns + background + bowlsLeft + bowlsRight }

        subscript(stem: SitStem) -> Double {
            switch stem {
            case .breath: breath
            case .voice: voice
            case .bells: bells
            case .returns: returns
            case .background: background
            case .bowlsLeft: bowlsLeft
            case .bowlsRight: bowlsRight
            }
        }
    }

    private func nextStems() -> Stems {
        let t = Double(frame) / sampleRate
        let background = background(t)
        return Stems(breath: breath(t),
                     voice: focusCue(t) + spokenFocus(t) + spokenReminder() + spokenWish(),
                     bells: minuteBell(t) + countBell(t) + focusBell(t) + closeBell(t) + bell(t),
                     returns: chime(),
                     background: background.center,
                     bowlsLeft: background.left,
                     bowlsRight: background.right)
    }

    /// The practice's noise or tone, from the very first moment of the sit. Its swell starts
    /// over after a pause, and past the bell it fades away under the bell, or plays on when the sit does.
    /// Set to stop partway, it fades away then, or a struck bowl is left to ring out, and stays silent.
    /// Split by where its bowls sit: everything but a bowl meditation plays from the middle.
    private func background(_ t: Double) -> BowlSpread {
        guard noise != nil else { return BowlSpread() }
        // Paused, the output is already fading out; let the next resume swell in from silence.
        noiseLevel = gain < 1 && clock.paused.load(ordering: .relaxed) ? 0 : min(1, noiseLevel + noiseStep)
        let afterBell = max(0, t - plan.totalDuration)
        let tail = plan.continuesAfterBell ? 1 : max(0, 1 - afterBell / Self.noiseTailSeconds)
        var level = Self.ease(noiseLevel) * Self.ease(tail)
        if let stops = noiseStops, t >= stops {
            guard t < noiseGone else { return BowlSpread() }
            if noise!.ringOutSeconds != nil {
                if !noiseFallingSilent {
                    noiseFallingSilent = true
                    noise!.fallSilent()
                }
            } else {
                level *= Self.ease(max(0, 1 - (t - stops) / Self.noiseFadeAwaySeconds))
            }
        }
        guard level > 0 else { return BowlSpread() }
        return noise!.nextSpread() * (noiseAmplitude * level)
    }

    /// An S-curve, so fades start and end softly instead of at a sudden slope.
    static func ease(_ x: Double) -> Double {
        x * x * (3 - 2 * x)
    }

    /// The breath, as loud as `SessionPlan.breathCue` has it.
    ///
    /// Rising for the inhale, a brief higher swell for the top-up, a long fall for the exhale,
    /// between the pitches set in `tones`, in the chosen sound. A hold keeps a soft steady tone
    /// where the breath left off: high when full, low when empty. A recorded breath plays instead when
    /// there is one, and its holds are quiet.
    private func breath(_ t: Double) -> Double {
        guard breathHeard else { return 0 }
        // Before the bell the breath is handed back, its cue fading away.
        let cue = plan.breathCue(at: t)
        return cue > 0 ? cue * breathTone(t) : 0
    }

    private func breathTone(_ t: Double) -> Double {
        let moment = plan.moment(at: t)
        if breathClips.isOn { return breathClips.sample(moment) }
        let p = moment.progress
        guard let frequency = tones.frequency(moment.phase, progress: p) else { return 0 }
        let amplitude: Double
        switch moment.phase {
        case .inhale: amplitude = 0.09 * sin(.pi * p)
        case .topUp: amplitude = 0.07 * sin(.pi * p)
        case .holdIn: amplitude = 0.03 * hold(p)
        case .exhale: amplitude = 0.08 * min(1, p * 10) * (1 - p)
        case .holdOut: amplitude = 0.04 * hold(p)
        case .settling, .open, .focus, .closing, .overtime, .finished: return 0
        }
        guard tones.sound == .wave else { return amplitude * timbres.next(tones.sound, frequency: frequency) }
        breathPhase = (breathPhase + frequency / sampleRate).truncatingRemainder(dividingBy: 1)
        return amplitude * sin(2 * .pi * breathPhase)
    }

    /// Fades in and out quickly so the hold reads as one steady tone between the breaths.
    private func hold(_ p: Double) -> Double {
        min(1, p * 8, (1 - p) * 8)
    }

    /// The chosen return sound, once from its strike for each return still ringing, faded out
    /// quickly for one taken back, then the undo sound over it.
    private func chime() -> Double {
        var sample = undo()
        guard !chimeStarts.isEmpty else { return sample }
        for (start, cut) in zip(chimeStarts, chimeCuts) {
            let index = frame - start
            guard index < returnSamples.count else { continue }
            let left = frame < cut ? 1 : max(0, 1 - Double(frame - cut) / Double(cutFrames))
            sample += Double(returnSamples[index]) * left * left
        }
        // The oldest ends first, so finished ones are always at the front.
        if frame - chimeStarts[0] >= returnSamples.count - 1 {
            chimeStarts.removeFirst()
            chimeCuts.removeFirst()
        }
        return sample
    }

    /// The undo sound, from where it began, once.
    private func undo() -> Double {
        guard let start = undoStart else { return 0 }
        let index = frame - start
        guard index < undoSamples.count else {
            undoStart = nil
            return 0
        }
        return Double(undoSamples[index])
    }

    /// The chosen minute bell, quieter than the closing bell, so it marks the minute without
    /// pulling attention away from the breath.
    private func minuteBell(_ t: Double) -> Double {
        guard !minuteBellSamples.isEmpty else { return 0 }
        let strike: Int
        if let minuteBellStrike {
            strike = minuteBellStrike
        } else {
            guard let bell = plan.minuteBell(at: t) else { return 0 }
            // Counted in whole frames, so every sample of the bell plays exactly once, in order.
            strike = Int((bell.time * sampleRate).rounded())
        }
        let index = frame - strike
        guard index >= 0, index < minuteBellSamples.count else { return 0 }
        return Double(minuteBellSamples[index])
    }

    /// The soft bell of each counted breath, its pitch climbing from one to ten. One may still be
    /// ringing as the next begins, so every bell still sounding is summed. Like the breath, the count
    /// is handed back before the bell, each bell softer than the last over the release.
    private func countBell(_ t: Double) -> Double {
        guard countBells, let pace = plan.countSeconds, let latest = plan.count(at: t)?.index
                ?? (t >= plan.guidedEnd ? Int((plan.guidedDuration - 1e-9) / pace) : nil) else { return 0 }
        var sample = 0.0
        var index = latest
        while index >= 0 {
            let start = plan.leadIn + Double(index) * pace
            let dt = t - start
            guard dt < countRing else { break }
            let cue = plan.breathCue(at: start)
            if cue > 0 { sample += cue * CountBell.sample(number: SessionPlan.countNumber(index), dt: dt, ring: countRing) }
            index -= 1
        }
        return sample
    }

    /// A soft, rounded tone at the start of each focus, swelling in rather than struck, so it
    /// invites attention to move without startling it. It climbs an octave across the sequence,
    /// so a body scan's cue rises with attention from the feet to the crown.
    private func focusCue(_ t: Double) -> Double {
        guard !focusBells, let mark = plan.markIndex(at: t).flatMap(plan.mark) else { return 0 }
        let dt = t - mark.start
        guard dt < Self.focusCueSeconds else { return 0 }
        let frequency = Self.focusCueFrequency(index: mark.bell, of: mark.bells)
        let envelope = exp(-dt * 1.2) * min(1, dt / 0.15)
        let partials = sin(2 * .pi * frequency * dt) + 0.25 * sin(2 * .pi * 2 * frequency * dt)
        return 0.05 * envelope * partials
    }

    static let focusCueSeconds = 4.0

    /// The bell struck at the start of each focus when bells mark them, its pitch rising from the
    /// first focus to the last, or falling in a scan from the head; in a sweeping scan, high at the
    /// head and low at the feet. One may still be ringing when the next is struck, in a short sit
    /// with many parts, so every bell still sounding is summed. The last rings out on its own
    /// under the closing wishes or the bell rather than being cut off by them.
    private func focusBell(_ t: Double) -> Double {
        guard focusBells, t >= plan.leadIn, plan.markCount > 0,
              var index = plan.markIndex(at: min(t, plan.guidedEnd - 1e-6)) else { return 0 }
        var sample = 0.0
        while index >= 0, let mark = plan.mark(index) {
            let dt = t - mark.start
            guard dt < CountBell.focusRing else { break }
            sample += CountBell.focusSample(index: mark.bell, of: mark.bells, dt: dt)
            index -= 1
        }
        return sample
    }

    /// The bell that opens the closing wishes: Loving-kindness's for all beings. Even in a sit whose
    /// voice says the wish, the bell comes first, as a tone comes before each focus's name.
    private func closeBell(_ t: Double) -> Double {
        guard let start = plan.closeStart else { return 0 }
        let dt = t - start
        guard dt >= 0, dt < CountBell.focusRing else { return 0 }
        return CountBell.focusSample(index: MettaClose.bell.index, of: MettaClose.bell.of, dt: dt)
    }

    /// The recorded closing wish, once, a moment after the close's bell.
    private func spokenWish() -> Double {
        guard !wish.isEmpty, let start = plan.closeStart else { return 0 }
        let index = frame - Int(((start + MettaClose.wishDelay) * sampleRate).rounded())
        guard index >= 0, index < wish.count else { return 0 }
        return wishLevel * Double(wish[index])
    }

    /// The recorded name of the focus, a moment after its tone has begun to swell.
    private func spokenFocus(_ t: Double) -> Double {
        guard !clips.clips.isEmpty, let start = plan.focusStart(at: t) else { return 0 }
        let index = Int((t - start - FocusSpeech.delayAfterCue) * sampleRate)
        guard index >= 0, let clip = clips.clip(for: plan.moment(at: t).focus), index < clip.count else { return 0 }
        return voiceLevel * Double(clip[index])
    }

    /// The recorded allowing reminder, once, at its moment. No tone comes before it: a tone means
    /// attention moves on, and here it stays where it is.
    private func spokenReminder() -> Double {
        guard !reminder.isEmpty, let at = plan.reminderAt else { return 0 }
        // Counted in whole frames, like the minute bell, so every sample plays exactly once.
        let index = frame - Int((at * sampleRate).rounded())
        guard index >= 0, index < reminder.count else { return 0 }
        return reminderLevel * Double(reminder[index])
    }

    /// The recordings are levelled to about -26 LUFS, peaking near -12 dB. At the default volume
    /// they then peak near -20 dB, alongside the breath cues and well under the closing bell.
    static func voiceLevel(volume: Double) -> Double { 0.6 * min(1, max(0, volume)) }

    /// The voice volume a practice starts with, out of 1.
    static let defaultVoiceVolume = 0.6

    /// From G3 up an octave to G4 across the focuses; a single focus sounds in the middle.
    static func focusCueFrequency(index: Int, of count: Int) -> Double {
        guard count > 1 else { return 196 * pow(2, 0.5) }
        return 196 * pow(2, Double(index) / Double(count - 1))
    }

    /// One breath of `pattern` as the sit plays it, for hearing the cue before choosing it.
    static func oneBreath(pattern: BreathPattern, breath: [BreathSets.Kind: [BreathTake]]?, level: Double,
                          tones: BreathTones = BreathTones(), sampleRate: Double) -> [Float] {
        let plan = SessionPlan(minutes: 0, pattern: pattern, leadIn: 0)
        let clips = breath.map { BreathClips(plan: plan, recordings: $0, sampleRate: sampleRate, level: level) } ?? .none
        let voice = CueVoice(plan: plan, clock: AudioClock(sampleRate: sampleRate),
                             background: BackgroundSound(kind: .off), breathClips: clips, tones: tones)
        let frames = Int(pattern.cycle * sampleRate)
        guard frames > 0, let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))
        else { return [] }
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }

    private func bell(_ t: Double) -> Double {
        let dt = t - plan.totalDuration
        guard dt >= 0, dt < 6 else { return 0 }
        let envelope = exp(-dt * 0.9) * min(1, dt * 200)
        let partials = sin(2 * .pi * 523.25 * dt) + 0.4 * sin(2 * .pi * 784 * dt) + 0.2 * sin(2 * .pi * 1046.5 * dt)
        return 0.1 * envelope * partials
    }
}
