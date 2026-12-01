import SwiftUI

/// How Body scan moves through the body, in its settings: up once, down once, or in sweeps, with
/// how long each sweep takes. Choosing one plays how it will sound: the bells rising or falling, or
/// a sweep's turns. The previews play through the settings page's own player.
struct ScanPatternSection: View {
    let preview: SoundPreview
    let voice: FocusSpeech
    @AppStorage(ScanPattern.storageKey) private var pattern = ScanPattern.default
    @AppStorage(SweepMinutes.storageKey) private var sweepMinutes = SweepMinutes.standard
    @AppStorage private var cue: FocusCue
    @AppStorage(FocusParts.storageKey) private var parts = FocusParts.standard

    init(preview: SoundPreview, voice: FocusSpeech) {
        self.preview = preview
        self.voice = voice
        _cue = AppStorage(wrappedValue: .default, FocusCue.storageKey(.bodyScan))
    }

    var body: some View {
        Section {
            ForEach(ScanPattern.allCases) { choice($0) }
            if pattern == .sweeps {
                Stepper(value: minutesBinding, in: SweepMinutes.range) {
                    LabeledContent {
                        Text(SitLengths.label(SweepMinutes.clamped(sweepMinutes))).monospacedDigit()
                    } label: {
                        Label("Minutes a sweep", systemImage: "arrow.up.arrow.down")
                    }
                }
                .accessibilityHint("How long one sweep takes, head to feet or feet to head.")
                .changedMark(SweepMinutes.clamped(sweepMinutes) != SweepMinutes.standard)
                Button("Hear the turns", systemImage: "play.fill", action: play)
            }
        } header: {
            Text("Pattern")
        } footer: {
            Text(footer)
        }
    }

    private var minutesBinding: Binding<Int> {
        Binding { SweepMinutes.clamped(sweepMinutes) } set: { sweepMinutes = $0 }
    }

    private func choice(_ option: ScanPattern) -> some View {
        Button {
            withAnimation(Motion.change) { pattern = option }
            play()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .foregroundStyle(.primary)
                    Text(option.detail)
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if pattern == option {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(pattern == option && option != .default)
        .accessibilityAddTraits(pattern == option ? .isSelected : [])
        .accessibilityHint("Chooses this pattern and plays its bells.")
    }

    /// The pattern's bells: every part's, rising or falling, or a sweep's three turns.
    private func play() {
        voice.stop()
        switch pattern {
        case .sweeps:
            preview.playOnce { rate in CountBell.sweepTurns(sampleRate: rate) }
        case .up, .down:
            let count = SessionMode.bodyScan.focusCount(cue: .bells, parts: parts)
            let falling = pattern == .down
            preview.playOnce { rate in CountBell.focusSequence(count: count, falling: falling, sampleRate: rate) }
        }
    }

    private var footer: String {
        switch pattern {
        case .up:
            String(localized: "Up is how Mindfulness-Based Stress Reduction teaches the scan. Down starts at the head, as Vipassana courses do. Sweeps move through the body again and again.", comment: "Practice settings, Body scan, Pattern: the footer, with Up chosen")
        case .down:
            String(localized: "From the head down to the feet, as Vipassana courses teach it, then the whole body until the bell. The bells fall from part to part, so you know how far down you are with your eyes closed.", comment: "Practice settings, Body scan, Pattern: the footer, with Down chosen")
        case .sweeps:
            String(localized: "Attention sweeps from the head down to the feet, then back up, as many times as the sit holds, and the last minute or so rests with the whole body. A high bell marks each start from the head and a low one each start from the feet; between them, the sweep flows on its own. Sweeps can be open-ended, with no bell to sit towards.", comment: "Practice settings, Body scan, Pattern: the footer, with Sweeps chosen")
        }
    }
}

/// Ending a sit with good wishes for all beings, in Natural breath's and Body scan's settings: on or
/// off, how many minutes before the bell, and whether the voice says the wish.
struct MettaCloseSection: View {
    let mode: SessionMode
    let preview: SoundPreview
    let voice: FocusSpeech
    @AppStorage private var close: MettaClose
    @AppStorage private var voiceVolume: Double
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    @AppStorage private var cue: FocusCue
    @AppStorage(ScanPattern.storageKey) private var pattern = ScanPattern.default
    /// Whether the practice's chosen length is open-ended, which has no end to count back from.
    private let isOpenEnded: Bool

    init(mode: SessionMode, preview: SoundPreview, voice: FocusSpeech) {
        self.mode = mode
        self.preview = preview
        self.voice = voice
        _close = AppStorage(wrappedValue: MettaClose(), MettaClose.storageKey(mode))
        _voiceVolume = AppStorage(wrappedValue: CueVoice.defaultVoiceVolume, SessionController.voiceVolumeKey(mode))
        _cue = AppStorage(wrappedValue: .default, FocusCue.storageKey(mode))
        isOpenEnded = LengthChoice.savedMinutes(for: mode) == nil
    }

    var body: some View {
        Section {
            Toggle(isOn: $close.isOn.animation(Motion.change)) {
                Label("Close with mettā", systemImage: "heart")
            }
            .changedMark(close.isOn)
            .accessibilityHint("The last minutes of the sit turn to good wishes for all beings.")
            if close.isOn {
                Stepper(value: $close.minutes, in: MettaClose.minutesRange) {
                    LabeledContent {
                        Text(SitLengths.label(close.minutes)).monospacedDigit()
                    } label: {
                        Label("Minutes before the bell", systemImage: "timer")
                    }
                }
                .changedMark(close.minutes != MettaClose().minutes)
                // The words quoted are `MettaClose.wish`, the voice's line: keep them in step.
                Toggle(isOn: $close.speaks) {
                    Label("Say \u{201C}may all beings be well\u{201D}", systemImage: "waveform")
                }
                .changedMark(!close.speaks)
                .accessibilityHint("A soft voice says the wish once, just after the bell that begins the close.")
                if close.speaks && !otherVolumeShown {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $voiceVolume, in: 0.1...1) { editing in
                            if !editing { play() }
                        }
                        .accessibilityLabel("Voice volume")
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                    .changedMark(voiceVolume != CueVoice.defaultVoiceVolume)
                }
                Button("Hear the close", systemImage: "play.fill", action: play)
            }
        } header: {
            Text("Closing")
        } footer: {
            Text(footer)
        }
        .disabled(isOpenEnded)
    }

    /// Whether the page already shows the practice's voice volume elsewhere: Natural breath's Voice
    /// section always does, Body scan's cues only while the voice names its parts.
    private var otherVolumeShown: Bool {
        switch mode {
        case .bodyScan: cue == .voice && pattern != .sweeps
        default: true
        }
    }

    /// The close's bell, then the wish a moment later, as a sit plays them.
    private func play() {
        voice.stop()
        preview.playOnce { rate in
            CountBell.focusStrike(index: MettaClose.bell.index, of: MettaClose.bell.of, sampleRate: rate)
        }
        guard close.speaks else { return }
        let voice = voice, volume = voiceVolume
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MettaClose.wishDelay))
            voice.volume = volume
            voice.sampleWish()
        }
    }

    private var footer: String {
        var text = String(localized: "Vipassana courses end each sit with mettā, good wishes for everyone. With this on, a soft bell marks the turn and the last minutes go to wishing all beings well, silently, in your own words if you like. The close never takes more than two fifths of a sit.", comment: "Practice settings, Natural breath and Body scan, Closing: the footer")
        if isOpenEnded {
            text += " " + String(localized: "This practice is set to open, with no bell to count back from, so it doesn't close this way. Choose a length to turn it on.", comment: "Practice settings, Closing: the footer's last sentence, while the practice's chosen length is open-ended")
        } else if storedHapticsOnly && Hardware.hasHaptics {
            text += " " + String(localized: "With Haptics only on, two taps mark the turn and nothing is said.", comment: "Practice settings, Closing: the footer's last sentence, with Haptics only on in Settings")
        }
        return text
    }
}
