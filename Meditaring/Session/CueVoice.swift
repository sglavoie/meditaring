import AVFoundation
import CoreAudio

/// Synthesizes every sample from the plan and the frame count. Its mutable state is touched
/// only by the render thread, which is what makes the unchecked conformance sound.
final class CueVoice: @unchecked Sendable {
    let plan: SessionPlan
    let clock: AudioClock
    let sampleRate: Double
    let audible: Bool
    var noise: NoiseGenerator?
    let noiseAmplitude: Double
    /// The background sound's own level, 0...1. It rises slowly from silence when the sit begins
    /// and again after each pause, so it never starts abruptly.
    var noiseLevel = 0.0
    let noiseStep: Double
    /// Seconds into the sit when the background sound starts falling silent for good, if it does.
    let noiseStops: Double?
    /// When it's gone: no samples are made after that.
    let noiseGone: Double
    var noiseFallingSilent = false
    let clips: FocusClips
    let voiceLevel: Double
    /// The recorded allowing reminder, played at `plan.reminderAt`; empty for none.
    let reminder: [Float]
    let reminderLevel: Double
    /// The recorded closing wish, played just after the close's bell; empty for none.
    let wish: [Float]
    let wishLevel: Double
    /// A person breathing in place of the tones, when the practice chose it and has recordings.
    let breathClips: BreathClips
    /// The pitches the breath tones glide between, and the sound they glide as.
    let tones: BreathTones
    /// The tones' sounds besides the wave.
    var timbres: BreathTimbres
    /// Whether the breath is heard at all; false when the practice's breath is felt only.
    let breathHeard: Bool
    /// Whether a soft bell rings at each counted breath; false when the sit doesn't count them.
    let countBells: Bool
    /// How long each count's bell rings, by 60 dB.
    let countRing: Double
    /// Whether each focus is marked by a rising bell rather than the soft tone that comes before a name.
    let focusBells: Bool
    /// The minute bell, rendered once: empty when minute bells are off or the sit is silent.
    let minuteBellSamples: [Float]
    /// The return sound, rendered once: empty when the sit is silent.
    let returnSamples: [Float]
    /// The sound of a return taken back, rendered once: empty when the sit is silent, or when
    /// returns are only felt, since then the undo is felt too.
    let undoSamples: [Float]

    var frame = 0
    var breathPhase = 0.0
    var lastChimeRequest = 0
    /// Where each return still ringing began, oldest first. Returns close together ring over each
    /// other rather than cut each other off; reserved up front, so the render thread never allocates.
    var chimeStarts: [Int] = []
    /// Beside each of `chimeStarts`, the frame its ring was cut at, as its return was taken back;
    /// `Int.max` while it rings on as struck.
    var chimeCuts: [Int] = []
    var lastUndoRequest = 0
    var lastCutRequest = 0
    /// Where the undo sound began, while it plays.
    var undoStart: Int?
    /// Output level, ramped so pausing and resuming fade rather than click.
    var gain = 1.0
    let gainStep: Double
    /// `cutSeconds` in frames.
    let cutFrames: Int
    /// Output level for muting, apart from `gain`: muted time is still sit time.
    var muteGain = 1.0
    let muteStep: Double
    /// For tests only: the frame a minute bell is struck at, in place of the one the plan chooses.
    /// Nil, as in every sit, leaves the choice to `SessionPlan.minuteBell(at:)`.
    var minuteBellStrike: Int?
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
}
