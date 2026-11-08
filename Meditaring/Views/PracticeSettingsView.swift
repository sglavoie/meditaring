import SwiftUI

/// One practice's own settings, opened from the wrench on its page. Each practice keeps its own.
struct PracticeSettingsView: View {
    let mode: SessionMode
    @Environment(\.dismiss) private var dismiss
    @AppStorage private var sound: BackgroundSound
    @AppStorage private var minuteBells: Bool
    @AppStorage private var minuteBell: MinuteBell
    @AppStorage private var speaksFocuses: Bool
    @AppStorage private var remindsToAllow: Bool
    @AppStorage private var voiceVolume: Double
    @State private var sampleVoice = FocusSpeech()
    @AppStorage private var breathSound: BreathSound
    @AppStorage private var breathVolume: Double
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(BreathTones.storageKey) private var breathTones = BreathTones()
    /// Which set the next "hear it" plays, so tapping again hears another.
    @State private var sampleBreathSet = 0
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @State private var preview = SoundPreview()
    /// Taps one breath when the breath cue is Haptics.
    @State private var breathTaps = SessionHaptics()
    @State private var listening = false

    init(mode: SessionMode) {
        self.mode = mode
        _sound = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
        _minuteBell = AppStorage(wrappedValue: MinuteBell.standard, MinuteBell.storageKey(mode))
        _speaksFocuses = AppStorage(wrappedValue: true, SessionController.speaksFocusesKey(mode))
        _remindsToAllow = AppStorage(wrappedValue: false, SessionController.remindsToAllowKey(mode))
        _voiceVolume = AppStorage(wrappedValue: CueVoice.defaultVoiceVolume, SessionController.voiceVolumeKey(mode))
        _breathSound = AppStorage(wrappedValue: .tones, BreathSound.storageKey(mode))
        _breathVolume = AppStorage(wrappedValue: BreathSound.defaultVolume, BreathSound.volumeKey(mode))
    }

    var body: some View {
        NavigationStack {
            PaletteForm {
                if hapticsOnly {
                    Section { silentSitsNotice }
                }
                if !mode.focuses.isEmpty || mode.allowingReminder != nil {
                    Section {
                        if !mode.focuses.isEmpty {
                            Toggle(isOn: $speaksFocuses) {
                                Label(mode == .openAwareness ? "Speak at the start" : "Speak each \(focusNoun)",
                                      systemImage: "waveform")
                            }
                            .accessibilityHint("A soft voice names each \(focusNoun) as it begins, so you can keep your eyes closed.")
                        }
                        if let words = mode.allowingReminder {
                            Toggle(isOn: $remindsToAllow) {
                                Label("Say \u{201C}\(words)\u{201D} midway", systemImage: "leaf")
                            }
                            .accessibilityHint("Once, halfway through the sit, a soft voice reminds you to let whatever is there be there.")
                        }
                        Group {
                            HStack {
                                Image(systemName: "speaker.fill")
                                    .foregroundStyle(.secondary)
                                Slider(value: $voiceVolume, in: 0.1...1) { editing in
                                    if !editing { playSample() }
                                }
                                .accessibilityLabel("Voice volume")
                                Image(systemName: "speaker.wave.3.fill")
                                    .foregroundStyle(.secondary)
                            }
                            Button("Hear the voice", systemImage: "play.fill", action: playSample)
                        }
                        .disabled(!speaksAtAll)
                    } header: {
                        Text("Voice")
                    } footer: {
                        Text(voiceFooter)
                    }
                }
                // Only for a paced breath. The human breath waits until the app has recordings to breathe with.
                if pattern != nil {
                    Section {
                        ForEach(BreathSound.offered(recordings: BreathSets.bundled.isAvailable)) { breathChoice($0) }
                        if breathSound == .human {
                            HStack {
                                Image(systemName: "speaker.fill")
                                    .foregroundStyle(.secondary)
                                Slider(value: $breathVolume, in: 0.1...1) { editing in
                                    if !editing { playBreath() }
                                }
                                .accessibilityLabel("Breathing volume")
                                Image(systemName: "speaker.wave.3.fill")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } header: {
                        Text("Breath cue")
                    } footer: {
                        Text(breathFooter)
                    }
                }
                Section {
                    choice(.off)
                } header: {
                    Text("Background sound").fontDesign(.serif)
                }
                Section("Noise") {
                    ForEach(BackgroundSound.Kind.noises) { choice($0) }
                }
                Section("Singing bowls") {
                    ForEach(BackgroundSound.Kind.bowls) { choice($0) }
                }
                Section {
                    ForEach(BackgroundSound.Kind.tones) { choice($0) }
                } header: {
                    Text("Tones").fontDesign(.serif)
                }
                Section {
                    // On the rows, not the section: a section's `disabled` doesn't reach its rows.
                    Group {
                        HStack {
                            Image(systemName: "speaker.fill")
                                .foregroundStyle(.secondary)
                            Slider(value: $sound.volume, in: 0.05...1)
                                .accessibilityLabel("Background sound volume")
                            Image(systemName: "speaker.wave.3.fill")
                                .foregroundStyle(.secondary)
                        }
                        Picker(selection: $sound.fadeAfter) {
                            Text("The whole sit").tag(Int?.none)
                            ForEach(BackgroundSound.fadeChoices, id: \.self) { minutes in
                                Text("The first \(minutes) min").tag(Int?.some(minutes))
                            }
                        } label: {
                            Label("Plays for", systemImage: "timer")
                        }
                        .accessibilityHint("Lets the sound fall silent partway through, so the rest of the sit is quiet.")
                        Button {
                            listening.toggle()
                        } label: {
                            // A form draws a label button's title in primary and its icon in the
                            // tint, enabled or not, so dim both by hand while there's nothing to hear.
                            Label {
                                Text(listening ? "Stop listening" : "Listen")
                                    .foregroundStyle(sound.kind == .off ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                            } icon: {
                                Image(systemName: listening ? "stop.fill" : "play.fill")
                                    .foregroundStyle(sound.kind == .off ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
                            }
                        }
                    }
                    .disabled(sound.kind == .off)
                } header: {
                    Text("Volume")
                } footer: {
                    Text(soundFooter)
                }
                Section {
                    Toggle(isOn: $minuteBells.animation()) {
                        Label("Bell each minute", systemImage: "bell")
                    }
                    .accessibilityHint("Rings a bell at every minute of the sit, or taps gently when sits are silent.")
                    if minuteBells {
                        ForEach(MinuteBell.allCases) { bellChoice($0) }
                    }
                } header: {
                    Text("Bells")
                } footer: {
                    Text(bellFooter)
                }
            }
            .navigationTitle("\(mode.title) settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .onChange(of: listening) { _, on in on ? preview.play(sound) : preview.stop() }
        .onChange(of: sound) { _, sound in
            if sound.kind == .off { listening = false } else { preview.update(sound) }
        }
        .onDisappear {
            preview.stopAll()
            breathTaps.stop()
            sampleVoice.stop()
        }
    }

    /// The practice's paced breath with the meditator's own counts; nil when it has none.
    private var pattern: BreathPattern? { mode.pattern(box: boxTiming, sigh: sighTiming) }

    /// One breath as the sit plays it, from the next set in turn.
    private func playBreath() {
        guard let pattern else { return }
        guard breathSound.isHeard else {
            preview.stopAll()
            breathTaps.oneBreath(pattern)
            return
        }
        let sets = BreathSets.bundled
        let usable = sets.usable
        let set = breathSound == .human && !usable.isEmpty ? usable[sampleBreathSet % usable.count] : nil
        if set != nil { sampleBreathSet += 1 }
        let level = BreathSound.level(volume: breathVolume)
        let tones = breathTones
        preview.playOnce { rate in
            let recordings = set.map { BreathTake.load(sets.urls(set: $0), sampleRate: rate) }
            return CueVoice.oneBreath(pattern: pattern, breath: recordings, level: level, tones: tones,
                                      sampleRate: rate)
        }
    }

    private var breathFooter: String {
        switch breathSound {
        case .tones:
            return "Tap one to hear a breath with your counts, or feel one with Haptics. The tones' sound and pitches are set for both paced practices in Settings, on the tree of all practice."
        case .haptics:
            return "The breath makes no sound. A tap marks the start of each step, firmest for breathing in, softest for a hold, so you can follow it without listening. Bells, returns, the voice and the background sound play as set. The taps come even when sits play sound only. Haptics need the screen on, so keep the phone unlocked. Tap Haptics to feel one breath."
        case .human:
            break
        }
        var text = "Each breath is recorded for your counts and plays at its own pace. Holds are quiet, as a held breath is. Tap Human breath to hear one."
        if BreathSets.bundled.usable.count > 1 {
            text += " Each sit breathes with a different recording than the last."
        }
        return text
    }

    private func breathChoice(_ sound: BreathSound) -> some View {
        Button {
            breathSound = sound
            playBreath()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(sound.title)
                        .foregroundStyle(.primary)
                    Text(sound.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if breathSound == sound {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(breathSound == sound ? .isSelected : [])
        .accessibilityHint(sound.isHeard ? "Chooses this breath cue and plays one breath." : "Chooses this breath cue and taps one breath.")
    }

    /// Whether the voice says anything in this practice's sits, for its volume and sample.
    private var speaksAtAll: Bool {
        (speaksFocuses && !mode.focuses.isEmpty) || (remindsToAllow && mode.allowingReminder != nil)
    }

    private func playSample() {
        sampleVoice.volume = voiceVolume
        if speaksFocuses && !mode.focuses.isEmpty {
            sampleVoice.sample(mode)
        } else {
            sampleVoice.sampleReminder(mode)
        }
    }

    /// What one step of the practice is called, for the voice setting.
    private var focusNoun: String {
        switch mode {
        case .bodyScan: "part of the body"
        case .lovingKindness: "person"
        default: "step"
        }
    }

    private var voiceFooter: String {
        var parts: [String] = []
        if mode == .openAwareness {
            parts.append("A soft voice says \u{201C}open awareness\u{201D} as the sit begins, after the opening tone.")
        } else if !mode.focuses.isEmpty {
            parts.append("A soft voice names each \(focusNoun) just after its tone, such as \u{201C}\(mode.spokenFocuses[0])\u{201D}. Off, the tone and taps alone mark each move.")
        }
        if let words = mode.allowingReminder {
            parts.append("Midway, it can say \u{201C}\(words)\u{201D} once, with no tone: a reminder to let whatever is there be there, a thought, an ache, restlessness, without fixing it. Off, nothing more is said until the bell.")
        }
        var text = parts.joined(separator: " ")
        if VoiceSets().lines.count > 1 {
            text += " Each sit uses a different recording than the last."
        }
        return text
    }

    private var soundFooter: String {
        var text = "Tap a sound to hear it, and tap it again to stop. In a sit, it starts with the sit, swelling in over a few seconds"
        if let minutes = sound.fadeAfter {
            text += sound.kind.isBowl && sound.kind != .bowlSung
                ? ". After \(minutes) minutes the bowl isn't struck again and rings out to silence, so you can settle with it and go on in quiet."
                : ". After \(minutes) minutes it fades slowly away, so you can settle with it and go on in quiet."
            text += " A shorter sit ends before then, with the sound fading under the closing bell."
        } else {
            text += ", and fades away under the closing bell, or plays on if you keep sitting."
        }
        text += " It fades out and back in around a pause."
        return text
    }

    private var bellFooter: String {
        guard minuteBells else {
            return "A bell can mark every whole minute from the first breath. A silent sit feels one soft tap instead."
        }
        return "The bell marks every whole minute from the first breath, softer than the closing bell. Tap one to hear it."

    }

    /// Haptics only silences every sit, while the previews here still play. Said first, not in a
    /// footer, with the way out right beside it.
    private var silentSitsNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("Haptics only is on in Settings, so sits are silent: no voice, background sound or bells. You can still listen to them here. Taps stand in for the bells.")
                    .font(.subheadline)
            } icon: {
                Image(systemName: "speaker.slash.fill")
                    .foregroundStyle(.orange)
            }
            Button("Play sounds during sits") {
                withAnimation { hapticsOnly = false }
            }
            .fontWeight(.semibold)
            // Only the button turns it off, not a tap anywhere on the notice.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Play sounds during sits") { hapticsOnly = false }
    }

    private func bellChoice(_ bell: MinuteBell) -> some View {
        Button {
            minuteBell = bell
            preview.ring(bell)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bell.title)
                        .foregroundStyle(.primary)
                    Text(bell.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if minuteBell == bell {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(minuteBell == bell ? .isSelected : [])
        .accessibilityHint("Chooses this bell and plays it.")
    }

    /// Like choosing a ringtone: tapping a sound chooses it and plays it, and tapping the one
    /// playing stops it. Off chooses silence and stops whatever was playing.
    private func choice(_ kind: BackgroundSound.Kind) -> some View {
        let playing = listening && sound.kind == kind && kind != .off
        return Button {
            if kind == .off {
                sound.kind = .off
            } else if sound.kind == kind {
                listening.toggle()
            } else {
                sound.kind = kind
                listening = true
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title)
                        .foregroundStyle(.primary)
                    if let detail = kind.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if playing {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(.tint)
                        .symbolEffect(.variableColor.iterative, isActive: playing)
                        .accessibilityHidden(true)
                }
                if sound.kind == kind {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(sound.kind == kind ? .isSelected : [])
        .accessibilityValue(playing ? "Playing" : "")
        .accessibilityHint(kind == .off ? "Chooses no background sound."
                           : playing ? "Stops playing this sound."
                           : "Chooses this background sound and plays it.")
    }
}

#Preview {
    PracticeSettingsView(mode: .natural)
}
