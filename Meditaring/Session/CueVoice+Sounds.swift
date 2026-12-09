import AVFoundation
import CoreAudio

extension CueVoice {
    /// The practice's noise or tone, from the very first moment of the sit. Its swell starts
    /// over after a pause, and past the bell it fades away under the bell, or plays on when the sit does.
    /// Set to stop partway, it fades away then, or a struck bowl is left to ring out, and stays silent.
    /// Split by where its bowls sit: everything but a bowl meditation plays from the middle.
    func background(_ t: Double) -> BowlSpread {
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
    func breath(_ t: Double) -> Double {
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
    func chime() -> Double {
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
    func minuteBell(_ t: Double) -> Double {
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
    func countBell(_ t: Double) -> Double {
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
    func focusCue(_ t: Double) -> Double {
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
    func focusBell(_ t: Double) -> Double {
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
    func closeBell(_ t: Double) -> Double {
        guard let start = plan.closeStart else { return 0 }
        let dt = t - start
        guard dt >= 0, dt < CountBell.focusRing else { return 0 }
        return CountBell.focusSample(index: MettaClose.bell.index, of: MettaClose.bell.of, dt: dt)
    }

    /// The recorded closing wish, once, a moment after the close's bell.
    func spokenWish() -> Double {
        guard !wish.isEmpty, let start = plan.closeStart else { return 0 }
        let index = frame - Int(((start + MettaClose.wishDelay) * sampleRate).rounded())
        guard index >= 0, index < wish.count else { return 0 }
        return wishLevel * Double(wish[index])
    }

    /// The recorded name of the focus, a moment after its tone has begun to swell.
    func spokenFocus(_ t: Double) -> Double {
        guard !clips.clips.isEmpty, let start = plan.focusStart(at: t) else { return 0 }
        let index = Int((t - start - FocusSpeech.delayAfterCue) * sampleRate)
        guard index >= 0, let clip = clips.clip(for: plan.moment(at: t).focus), index < clip.count else { return 0 }
        return voiceLevel * Double(clip[index])
    }

    /// The recorded allowing reminder, once, at its moment. No tone comes before it: a tone means
    /// attention moves on, and here it stays where it is.
    func spokenReminder() -> Double {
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

    func bell(_ t: Double) -> Double {
        let dt = t - plan.totalDuration
        guard dt >= 0, dt < 6 else { return 0 }
        let envelope = exp(-dt * 0.9) * min(1, dt * 200)
        let partials = sin(2 * .pi * 523.25 * dt) + 0.4 * sin(2 * .pi * 784 * dt) + 0.2 * sin(2 * .pi * 1046.5 * dt)
        return 0.1 * envelope * partials
    }
}
