import SwiftUI

/// What marks each move in Body scan and Loving-kindness, in their settings: rising bells or the
/// voice, one or the other. With bells, Body scan chooses how many parts to move through, and
/// Loving-kindness lets each person's bell be heard on its own, so the circle can be learnt by ear
/// before the eyes close. With the voice, how loud it speaks. The bells play through the settings
/// page's own player, so they stop with everything else when it closes.
struct FocusCueSection: View {
    let mode: SessionMode
    let preview: SoundPreview
    let voice: FocusSpeech
    @AppStorage private var cue: FocusCue
    @AppStorage(FocusParts.storageKey) private var parts = FocusParts.standard
    @AppStorage private var voiceVolume: Double
    /// The focus the voice sample said last, nil before the first: each tap moves on through what a
    /// sit would say, in order.
    @State private var spoken: Int?

    init(mode: SessionMode, preview: SoundPreview, voice: FocusSpeech) {
        self.mode = mode
        self.preview = preview
        self.voice = voice
        _cue = AppStorage(wrappedValue: .default, FocusCue.storageKey(mode))
        _voiceVolume = AppStorage(wrappedValue: CueVoice.defaultVoiceVolume, SessionController.voiceVolumeKey(mode))
    }

    var body: some View {
        Section {
            ForEach(FocusCue.allCases) { choice($0) }
            switch cue {
            case .bells:
                if mode.choosesParts {
                    Stepper(value: partsBinding, in: FocusParts.range) {
                        LabeledContent {
                            Text(count, format: .number).monospacedDigit()
                        } label: {
                            Label("Parts", systemImage: "square.stack.3d.up")
                        }
                    }
                    .accessibilityHint("How many parts the scan moves through, each marked by a bell a little higher than the last.")
                    .changedMark(FocusParts.clamped(parts) != FocusParts.standard)
                } else {
                    ForEach(Array(mode.listedFocuses.enumerated()), id: \.offset) { index, name in
                        personBell(index: index, name: name)
                    }
                }
                Button(mode.choosesParts ? String(localized: "Hear the bells", comment: "Practice settings, Body scan, Cues: plays every part's bell, from the first to the last")
                                         : String(localized: "Hear the whole circle", comment: "Practice settings, Loving-kindness, Cues: plays every person's bell in the circle's order"),
                       systemImage: "play.fill", action: playSequence)
            case .voice:
                HStack {
                    Image(systemName: "speaker.fill")
                        .foregroundStyle(.secondary)
                    Slider(value: $voiceVolume, in: 0.1...1) { editing in
                        if !editing { playVoice(advancing: false) }
                    }
                    .accessibilityLabel("Voice volume")
                    Image(systemName: "speaker.wave.3.fill")
                        .foregroundStyle(.secondary)
                }
                .changedMark(voiceVolume != CueVoice.defaultVoiceVolume)
                Button { playVoice() } label: {
                    LabeledContent {
                        Text(spokenWords)
                            .foregroundStyle(.secondary)
                            .contentTransition(.opacity)
                            .animation(Motion.change, value: spoken)
                    } label: {
                        Label("Hear the voice", systemImage: "play.fill")
                    }
                }
                .accessibilityValue(spokenWords)
                .accessibilityHint("Says the next line a sit would say, in order. Tap again for the one after.")
            }
        } header: {
            Text("Cues")
        } footer: {
            Text(footer)
        }
    }

    /// The number of focuses a sit will move through with the cue chosen.
    private var count: Int { mode.focusCount(cue: cue, parts: parts) }

    /// Kept inside its range even when the stored number isn't.
    private var partsBinding: Binding<Int> {
        Binding { FocusParts.clamped(parts) } set: { parts = $0 }
    }

    private func choice(_ option: FocusCue) -> some View {
        Button {
            withAnimation(Motion.change) { cue = option }
            switch option {
            case .bells: playSequence()
            case .voice: playVoice()
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .foregroundStyle(.primary)
                    Text(option.detail(mode))
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if cue == option {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(cue == option && option != .default)
        .accessibilityAddTraits(cue == option ? .isSelected : [])
        .accessibilityHint(option == .bells ? "Chooses rising bells and plays them." : "Chooses the voice and plays a sample.")
    }

    /// One person of the circle, with the bell that will mark their turn.
    private func personBell(index: Int, name: String) -> some View {
        Button {
            voice.stop()
            let total = count
            preview.playOnce { rate in CountBell.focusStrike(index: index, of: total, sampleRate: rate) }
        } label: {
            HStack {
                Text(name)
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "bell")
                    .foregroundStyle(.tint)
            }
            .contentShape(Rectangle())
        }
        .accessibilityHint("Plays the bell that marks this person's turn.")
    }

    private func playSequence() {
        voice.stop()
        let total = count
        preview.playOnce { rate in CountBell.focusSequence(count: total, sampleRate: rate) }
    }

    /// The line the sample said last, shown beside its button; empty before the first.
    private var spokenWords: String {
        let words = mode.spokenFocuses
        guard let spoken, words.indices.contains(spoken) else { return "" }
        return words[spoken]
    }

    /// Says the practice's next line, wrapping round after the last, so tapping again walks through
    /// everything a sit would say. `advancing` false says the last line heard again instead, for
    /// comparing volumes on the slider.
    private func playVoice(advancing: Bool = true) {
        let count = mode.spokenFocuses.count
        guard count > 0 else { return }
        preview.stopAll()
        voice.volume = voiceVolume
        let focus = advancing ? spoken.map { ($0 + 1) % count } ?? 0 : spoken ?? 0
        spoken = focus
        voice.sample(mode, focus: focus)
    }

    private var footer: String {
        var text: String
        switch (cue, mode) {
        case (.bells, .bodyScan):
            text = String(localized: "Each part gets an equal share of the sit. A bell marks the start of each one, a little higher than the last, so you can tell how far up the body you are with your eyes closed. The parts are yours to choose: with 10, they're the ones listed in the guide; with fewer, take in more of the body at each.", comment: "Practice settings, Body scan, Cues: the footer, with Rising bells chosen")
        case (.bells, _):
            text = String(localized: "Each person gets an equal share of the sit. A bell marks each turn, a little higher as the circle widens, so you know who comes next with your eyes closed. Tap a person to hear their bell.", comment: "Practice settings, Loving-kindness, Cues: the footer, with Rising bells chosen")
        case (.voice, .bodyScan):
            // The quoted word is `SessionMode.spokenFocuses`'s first: keep them in step.
            text = String(localized: "A soft voice names each of the 10 parts just after its tone, such as \u{201C}feet\u{201D}.", comment: "Practice settings, Body scan, Cues: the footer, with Voice chosen; the quoted word is what the voice says for the first part")
        case (.voice, _):
            text = String(localized: "A soft voice names each person just after its tone, such as \u{201C}yourself\u{201D}.", comment: "Practice settings, Loving-kindness, Cues: the footer, with Voice chosen; the quoted word is what the voice says for the first person")
        }
        if cue == .voice, VoiceSets().lines.count > 1 {
            text += " " + String(localized: "Each sit uses a different recording than the last.", comment: "Practice settings, Voice: the footer, when there are several recordings of the voice; follows the footer's other sentences")
        }
        if Hardware.hasHaptics {
            text += " " + String(localized: "Two gentle taps mark each move too, unless sits play sound only. With the phone face down or Haptics only on, the taps stand in for the sound.", comment: "Practice settings, Body scan and Loving-kindness, Cues: the footer's last sentence; 'Haptics only' names a setting")
        }
        return text
    }
}
