import SwiftUI

/// One practice's own settings, opened from the line above its lengths that says what its sit will
/// be. Each practice keeps its own.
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

    init(mode: SessionMode) {
        self.mode = mode
        _sound = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
        _minuteBell = AppStorage(wrappedValue: MinuteBell.standard, MinuteBell.storageKey(mode))
        _speaksFocuses = AppStorage(wrappedValue: true, SessionController.speaksFocusesKey(mode))
        _remindsToAllow = AppStorage(wrappedValue: true, SessionController.remindsToAllowKey(mode))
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
                BreathTimingSection(mode: mode)
                if mode.countsBreaths {
                    BreathCountSection(preview: preview, taps: breathTaps)
                }
                if !mode.focuses.isEmpty || mode.allowingReminder != nil {
                    Section {
                        if !mode.focuses.isEmpty {
                            Toggle(isOn: $speaksFocuses) {
                                Label(speakLabel, systemImage: "waveform")
                            }
                            .accessibilityHint(speakHint)
                        }
                        // The words quoted are `SessionMode.allowingReminder`'s, the voice's line: keep them in step.
                        if mode.allowingReminder != nil {
                            Toggle(isOn: $remindsToAllow) {
                                Label("Say \u{201C}let it be\u{201D} midway", systemImage: "leaf")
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
                    NavigationLink {
                        BackgroundSoundView(mode: mode)
                    } label: {
                        LabeledContent {
                            Text(sound.kind.title)
                        } label: {
                            Label("Background sound", systemImage: "waveform.path")
                        }
                    }
                    NavigationLink {
                        MinuteBellView(mode: mode)
                    } label: {
                        LabeledContent {
                            Text(minuteBells ? minuteBell.title : String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen"))
                        } label: {
                            Label("Bell each minute", systemImage: "bell")
                        }
                    }
                } header: {
                    Text("Sound")
                }
            }
            .wrappingInlineTitle(String(localized: "\(mode.title) settings", comment: "A practice's settings sheet: its title, 'Box breathing settings'"))
            .toolbar { Button("Done") { dismiss() } }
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
            return String(localized: "Tap one to hear a breath with your counts, or feel one with Haptics. The tones' sound and pitches are set for both paced practices in Settings, on the tree of all practice.", comment: "Practice settings, Breath cue: the footer, with Tones chosen; 'Haptics' names a choice above")
        case .haptics:
            return String(localized: "The breath makes no sound. A tap marks the start of each step, firmest for breathing in, softest for a hold, so you can follow it without listening. Bells, returns, the voice and the background sound play as set. The taps come even when sits play sound only. Haptics need the screen on, so keep the phone unlocked. Tap Haptics to feel one breath.", comment: "Practice settings, Breath cue: the footer, with Haptics chosen")
        case .human:
            break
        }
        var text = String(localized: "Each breath is recorded for your counts and plays at its own pace. Holds are quiet, as a held breath is. Tap Human breath to hear one.", comment: "Practice settings, Breath cue: the footer, with Human breath chosen")
        if BreathSets.bundled.usable.count > 1 {
            text += " " + String(localized: "Each sit breathes with a different recording than the last.", comment: "Practice settings, Breath cue: the footer, with Human breath chosen, when there are several recordings; follows the footer's other sentences")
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
                        .font(.sans(.footnote))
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

    /// The voice setting's switch, named for what one step of the practice is.
    private var speakLabel: String {
        switch mode {
        case .bodyScan: String(localized: "Speak each part of the body", comment: "Practice settings, Voice: the switch for naming each part, in Body scan")
        case .lovingKindness: String(localized: "Speak each person", comment: "Practice settings, Voice: the switch for naming each person, in Loving-kindness")
        default: String(localized: "Speak at the start", comment: "Practice settings, Voice: the switch for saying the practice's name as it begins, in Open awareness")
        }
    }

    private var speakHint: String {
        switch mode {
        case .bodyScan: String(localized: "A soft voice names each part of the body as it begins, so you can keep your eyes closed.", comment: "VoiceOver, Practice settings, Voice: what the switch does, in Body scan")
        case .lovingKindness: String(localized: "A soft voice names each person as it begins, so you can keep your eyes closed.", comment: "VoiceOver, Practice settings, Voice: what the switch does, in Loving-kindness")
        default: String(localized: "A soft voice names each step as it begins, so you can keep your eyes closed.", comment: "VoiceOver, Practice settings, Voice: what the switch does, in Open awareness")
        }
    }

    private var voiceFooter: String {
        var parts: [String] = []
        // The words quoted are the voice's own (`SessionMode.spokenFocuses`, `allowingReminder`): keep them in step.
        switch mode {
        case .openAwareness:
            parts.append(String(localized: "A soft voice says \u{201C}open awareness\u{201D} as the sit begins, after the opening tone.", comment: "Practice settings, Voice: the footer, in Open awareness; the quoted words are what the voice says"))
        case .bodyScan:
            parts.append(String(localized: "A soft voice names each part of the body just after its tone, such as \u{201C}feet\u{201D}. Off, the tone and taps alone mark each move.", comment: "Practice settings, Voice: the footer, in Body scan; the quoted word is what the voice says for the first part"))
        case .lovingKindness:
            parts.append(String(localized: "A soft voice names each person just after its tone, such as \u{201C}yourself\u{201D}. Off, the tone and taps alone mark each move.", comment: "Practice settings, Voice: the footer, in Loving-kindness; the quoted word is what the voice says for the first person"))
        case .natural, .cyclicSigh, .box: break
        }
        if mode.allowingReminder != nil {
            parts.append(String(localized: "Midway, it can say \u{201C}let it be\u{201D} once, with no tone: a reminder to let whatever is there be there, a thought, an ache, restlessness, without fixing it. Off, nothing more is said until the bell.", comment: "Practice settings, Voice: the footer, the switch for the reminder midway; the quoted words are what the voice says"))
        }
        var text = parts.joined(separator: " ")
        if VoiceSets().lines.count > 1 {
            text += " " + String(localized: "Each sit uses a different recording than the last.", comment: "Practice settings, Voice: the footer, when there are several recordings of the voice; follows the footer's other sentences")
        }
        return text
    }

    /// Haptics only silences every sit, while the previews here still play. Said first, not in a
    /// footer, with the way out right beside it.
    private var silentSitsNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text("Haptics only is on in Settings, so sits are silent: no voice, background sound or bells. You can still listen to them here. Taps stand in for the bells.")
                    .font(.sans(.subheadline))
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

}

#Preview {
    PracticeSettingsView(mode: .natural)
}
