import SwiftUI

/// One practice's own settings, opened from the line above its lengths that says what its sit will
/// be. Each practice keeps its own.
struct PracticeSettingsView: View {
    let mode: SessionMode
    /// Counted up by **Reset this practice**, to build the page again: every view on it then reads
    /// the removed settings' defaults afresh, wherever it keeps them.
    @State private var resets = 0

    var body: some View {
        PracticeSettingsPage(mode: mode) { resets += 1 }
            .id(resets)
    }
}

/// The page itself, built again after a reset.
private struct PracticeSettingsPage: View {
    let mode: SessionMode
    let didReset: () -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage private var sound: BackgroundSound
    @AppStorage private var music: SitMusic
    @AppStorage private var minuteBells: Bool
    @AppStorage private var minuteBell: MinuteBell
    @AppStorage private var speaksFocuses: Bool
    @AppStorage private var remindsToAllow: Bool
    @AppStorage private var voiceVolume: Double
    @State private var sampleVoice = FocusSpeech()
    @AppStorage private var storedBreathSound: BreathSound
    /// The breath cue chosen, as this device plays it.
    private var breathSound: BreathSound { BreathSound.playable(storedBreathSound) }
    @AppStorage private var breathVolume: Double
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(BreathTones.storageKey) private var breathTones = BreathTones()
    /// Body scan's pattern: a scan that sweeps has bells at its turns, and no cues to choose.
    @AppStorage(ScanPattern.storageKey) private var scanPattern = ScanPattern.default
    /// The closing wishes, whose spoken wish shares the practice's voice volume.
    @AppStorage private var mettaClose: MettaClose
    /// Which set the next "hear it" plays, so tapping again hears another.
    @State private var sampleBreathSet = 0
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    /// Haptics only, where the device has haptics to carry it.
    private var hapticsOnly: Bool { storedHapticsOnly && Hardware.hasHaptics }
    @State private var preview = SoundPreview()
    /// Taps one breath when the breath cue is Haptics.
    @State private var breathTaps = SessionHaptics()
    /// What's changed in this practice, for **Reset this practice**: its sections keep settings of
    /// their own, so this reads them all from the defaults.
    @State private var watch = SettingsWatch()
    @State private var confirmingReset = false

    init(mode: SessionMode, didReset: @escaping () -> Void) {
        self.mode = mode
        self.didReset = didReset
        _sound = AppStorage(wrappedValue: BackgroundSound(), BackgroundSound.storageKey(mode))
        _music = AppStorage(wrappedValue: SitMusic(), SitMusic.storageKey(mode))
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
        _minuteBell = AppStorage(wrappedValue: MinuteBell.standard, MinuteBell.storageKey(mode))
        _speaksFocuses = AppStorage(wrappedValue: true, SessionController.speaksFocusesKey(mode))
        _remindsToAllow = AppStorage(wrappedValue: true, SessionController.remindsToAllowKey(mode))
        _voiceVolume = AppStorage(wrappedValue: CueVoice.defaultVoiceVolume, SessionController.voiceVolumeKey(mode))
        _storedBreathSound = AppStorage(wrappedValue: .tones, BreathSound.storageKey(mode))
        _breathVolume = AppStorage(wrappedValue: BreathSound.defaultVolume, BreathSound.volumeKey(mode))
        _mettaClose = AppStorage(wrappedValue: MettaClose(), MettaClose.storageKey(mode))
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
                if let standard = SitWords.standard(mode) {
                    SitWordsSection(mode: mode, standard: standard)
                }
                if mode.choosesParts {
                    ScanPatternSection(preview: preview, voice: sampleVoice)
                }
                if mode.hasSteps {
                    if !(mode.choosesParts && scanPattern == .sweeps) {
                        FocusCueSection(mode: mode, preview: preview, voice: sampleVoice)
                    }
                } else if !mode.focuses.isEmpty || mode.allowingReminder != nil {
                    Section {
                        if !mode.focuses.isEmpty {
                            Toggle(isOn: $speaksFocuses) {
                                Label(speakLabel, systemImage: "waveform")
                            }
                            .accessibilityHint(speakHint)
                            .changedMark(!speaksFocuses)
                        }
                        // The words quoted are `SessionMode.allowingReminder`'s, the voice's line: keep them in step.
                        if mode.allowingReminder != nil {
                            Toggle(isOn: $remindsToAllow) {
                                Label("Say \u{201C}let it be\u{201D} midway", systemImage: "leaf")
                            }
                            .accessibilityHint("Once, halfway through the sit, a soft voice reminds you to let whatever is there be there.")
                            .changedMark(!remindsToAllow)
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
                            .changedMark(speaksAtAll && voiceVolume != CueVoice.defaultVoiceVolume)
                            Button("Hear the voice", systemImage: "play.fill", action: playSample)
                        }
                        .disabled(!speaksAtAll)
                    } header: {
                        Text("Voice")
                    } footer: {
                        Text(voiceFooter)
                    }
                }
                if mode.offersMettaClose {
                    MettaCloseSection(mode: mode, preview: preview, voice: sampleVoice)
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
                            .changedMark(breathVolume != BreathSound.defaultVolume)
                        }
                        tonesRow
                    } header: {
                        Text("Breath cue")
                    } footer: {
                        Text(breathFooter)
                    }
                    GuidedStartSection(mode: mode)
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
                    .changedMark(sound.kind != .off)
                    NavigationLink {
                        MusicView(mode: mode)
                    } label: {
                        LabeledContent {
                            Text(music.file.map(SitMusic.title) ?? String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen"))
                                .lineLimit(1)
                        } label: {
                            Label("Your music", systemImage: "music.note")
                        }
                    }
                    .changedMark(music.file != nil)
                    NavigationLink {
                        MinuteBellView(mode: mode)
                    } label: {
                        LabeledContent {
                            Text(minuteBells ? minuteBell.title : String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen"))
                        } label: {
                            Label("Bell each minute", systemImage: "bell")
                        }
                    }
                    .changedMark(minuteBells)
                } header: {
                    Text("Sound")
                }
                resetSection
            }
            .wrappingInlineTitle(String(localized: "\(mode.title) settings", comment: "A practice's settings sheet: its title, 'Box breathing settings'"))
            .toolbar { Button("Done") { dismiss() } }
            .debugSettingsPage(depth: 0) { name in
                switch name {
                case "background": AnyView(BackgroundSoundView(mode: mode))
                case "music": AnyView(MusicView(mode: mode))
                case "minuteBell": AnyView(MinuteBellView(mode: mode))
                case "tones": AnyView(tonesPage)
                default: nil
                }
            }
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
        case .tones where !Hardware.hasHaptics:
            return String(localized: "Tap one to hear a breath with your counts. Tones, below, sets their sound and pitches for both paced practices; it's also in Settings, under Fine-tuning.", comment: "Practice settings, Breath cue: the footer, with Tones chosen, on a device with no haptics; 'Tones' names the row below that opens the breath tones, 'Fine-tuning' the Settings page that also holds them")
        case .tones:
            return String(localized: "Tap one to hear a breath with your counts, or feel one with Haptics. Tones, below, sets their sound and pitches for both paced practices; it's also in Settings, under Fine-tuning.", comment: "Practice settings, Breath cue: the footer, with Tones chosen; 'Haptics' names a choice above, 'Tones' the row below that opens the breath tones, 'Fine-tuning' the Settings page that also holds them")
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
            storedBreathSound = sound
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
        .changedMark(breathSound == sound && sound != .tones)
        .accessibilityAddTraits(breathSound == sound ? .isSelected : [])
        .accessibilityHint(sound.isHeard ? "Chooses this breath cue and plays one breath." : "Chooses this breath cue and taps one breath.")
    }

    /// The breath tones, shared with the other paced practice, a row away from the cue they shape.
    /// The same page as in Fine-tuning, whose footer says it's for both practices.
    private var tonesRow: some View {
        NavigationLink {
            tonesPage
        } label: {
            LabeledContent {
                Text(breathTones.sound.title)
            } label: {
                Label("Tones", systemImage: "tuningfork")
            }
        }
        .changedMark(breathTones != BreathTones())
    }

    private var tonesPage: some View {
        PaletteForm { BreathTonesSection() }
            .navigationTitle("Breath tones")
            .navigationBarTitleDisplayMode(.inline)
    }

    /// Puts this practice's own settings back as the app has them, after asking. The breath tones
    /// stay, since the other paced practice shares them, and so do the sit lengths.
    private var resetSection: some View {
        Section {
            Button("Reset this practice", role: .destructive) { confirmingReset = true }
                .disabled(!watch.changes.practice(mode))
                .confirmationDialog(String(localized: "Reset \(mode.title)?", comment: "Practice settings: the question before resetting a practice's settings, 'Reset Box breathing?'"),
                                    isPresented: $confirmingReset, titleVisibility: .visible) {
                    Button("Reset this practice", role: .destructive) {
                        preview.stopAll()
                        breathTaps.stop()
                        sampleVoice.stop()
                        SettingChanges().resetPractice(mode)
                        didReset()
                    }
                } message: {
                    Text(resetMessage)
                }
        } footer: {
            Text(resetMessage)
        }
    }

    private var resetMessage: String {
        mode.pattern() != nil
            ? String(localized: "Puts this practice's settings on this page back as they first were, on every phone you sync. The breath tones stay as they are, since both paced practices share them.", comment: "Practice settings, Reset this practice: what it does, for the cyclic sigh and box breathing")
            : String(localized: "Puts this practice's settings on this page back as they first were, on every phone you sync.", comment: "Practice settings, Reset this practice: what it does")
    }

    /// Whether the voice says anything in this practice's sits, for its volume and sample.
    private var speaksAtAll: Bool {
        (speaksFocuses && !mode.focuses.isEmpty) || (remindsToAllow && mode.allowingReminder != nil)
            || (mode.offersMettaClose && mettaClose.isOn && mettaClose.speaks)
    }

    private func playSample() {
        sampleVoice.volume = voiceVolume
        if speaksFocuses && !mode.focuses.isEmpty {
            sampleVoice.sample(mode)
        } else if remindsToAllow && mode.allowingReminder != nil {
            sampleVoice.sampleReminder(mode)
        } else {
            sampleVoice.sampleWish()
        }
    }

    /// The voice setting's switch, for the one practice that has one: Open awareness, whose voice
    /// names it as it begins. The practices with steps choose between bells and the voice instead.
    private var speakLabel: String {
        String(localized: "Speak at the start", comment: "Practice settings, Voice: the switch for saying the practice's name as it begins, in Open awareness")
    }

    private var speakHint: String {
        String(localized: "A soft voice names each step as it begins, so you can keep your eyes closed.", comment: "VoiceOver, Practice settings, Voice: what the switch does, in Open awareness")
    }

    private var voiceFooter: String {
        var parts: [String] = []
        // The words quoted are the voice's own (`SessionMode.spokenFocuses`, `allowingReminder`): keep them in step.
        switch mode {
        case .openAwareness:
            parts.append(String(localized: "A soft voice says \u{201C}open awareness\u{201D} as the sit begins, after the opening tone.", comment: "Practice settings, Voice: the footer, in Open awareness; the quoted words are what the voice says"))
        // The practices with steps say theirs in `FocusCueSection`.
        case .natural, .cyclicSigh, .box, .bodyScan, .lovingKindness: break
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
                withAnimation { storedHapticsOnly = false }
            }
            .fontWeight(.semibold)
            // Only the button turns it off, not a tap anywhere on the notice.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Play sounds during sits") { storedHapticsOnly = false }
    }

}

#Preview {
    PracticeSettingsView(mode: .natural)
}
