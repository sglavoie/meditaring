import SwiftUI

/// What the breath tones sound like and the pitches they glide between, for the cyclic sigh and
/// box breathing alike. The sound comes first: a sine wave, a shh, a hum or a flute. Each end has
/// a slider for reaching it by ear and a field for typing an exact value in hertz,
/// and one breath of either practice can be heard with the meditator's own counts.
struct BreathTonesSection: View {
    @AppStorage(BreathTones.storageKey) private var tones = BreathTones()
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @State private var preview = SoundPreview()
    @FocusState private var editing: End?
    /// The breath being heard, if any, so its button reads Stop until it ends.
    @State private var hearing: Practice?
    @State private var hearingEnds: Task<Void, Never>?

    enum End: Hashable { case start, end }
    enum Practice { case sigh, box }

    var body: some View {
        Section {
            // Stacked like the pitches below: four choices beside the label would crowd at large text sizes.
            VStack(alignment: .leading, spacing: 8) {
                Label("Sound", systemImage: "waveform")
                Picker("Sound", selection: $tones.sound) {
                    ForEach(BreathTones.Sound.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .changedMark(tones.sound != BreathTones().sound)
            pitch(String(localized: "Starts at", comment: "Settings, Breath tones: the pitch the tone starts from as the breath comes in"), systemImage: "arrow.down.to.line", value: $tones.start, end: .start)
                .changedMark(tones.start != BreathTones().start)
            pitch(String(localized: "Ends at", comment: "Settings, Breath tones: the pitch the tone reaches at the top of the breath"), systemImage: "arrow.up.to.line", value: $tones.end, end: .end)
                .changedMark(tones.end != BreathTones().end)
            hearButton(String(localized: "Hear a cyclic sigh", comment: "Settings, Breath tones: plays one cyclic sigh with these tones"), stop: String(localized: "Stop the cyclic sigh", comment: "VoiceOver, Settings, Breath tones: stops the cyclic sigh playing"), practice: .sigh, pattern: .cyclicSigh(sighTiming))
            hearButton(String(localized: "Hear a box breath", comment: "Settings, Breath tones: plays one box breath with these tones"), stop: String(localized: "Stop the box breath", comment: "VoiceOver, Settings, Breath tones: stops the box breath playing"), practice: .box, pattern: .box(boxTiming))
            // Only the pitches: the sound is its own choice, made just above.
            Button("Reset to \(BreathTones.label(BreathTones().start)) \u{2192} \(BreathTones.label(BreathTones().end))") {
                tones = BreathTones(start: BreathTones().start, end: BreathTones().end, sound: tones.sound)
            }
            .disabled(tones.hasDefaultPitches)
        } header: {
            Text("Breath tones").sectionTitle()
        } footer: {
            Text(footer)
        }
        .onDisappear(perform: stopHearing)
    }

    private var footer: String {
        var text = String(localized: "For the cyclic sigh and box breathing, when their breath cue is Tones. Wave is a pure tone. Shh is a soft breath of sound that follows the same pitches three octaves up. Hum is a voice humming them with closed lips, and Flute a breathy wooden flute. The tone glides from the starting pitch up to the ending one as you breathe in, then back down as you breathe out. The top-up sip sounds a step above, and each hold rests where the breath left off. Any pitch from \(BreathTones.label(BreathTones.range.lowerBound)) to \(BreathTones.label(BreathTones.range.upperBound)) works.", comment: "Settings, Breath tones: the footer; Tones, Wave, Shh, Hum and Flute name choices above; the lowest and highest pitches, '40 Hz', '1000 Hz'")
        if tones.start == tones.end {
            text += " " + String(localized: "Both are the same now, so the tone keeps one pitch.", comment: "Settings, Breath tones: the footer, when both pitches are the same; follows its first sentences")
        } else if tones.start > tones.end {
            text += " " + String(localized: "The start is higher now, so the tone falls as you breathe in and rises as you breathe out.", comment: "Settings, Breath tones: the footer, when the starting pitch is the higher; follows its first sentences")
        }
        // The shh sits well above the pitches, and the hum's harmonics carry a low note on any speaker.
        if [.wave, .flute].contains(tones.sound), min(tones.start, tones.end) < 150 {
            text += " " + String(localized: "A phone's speaker barely plays below about 150 Hz; headphones carry the low notes.", comment: "Settings, Breath tones: the footer, when a pitch is very low; follows its first sentences")
        }
        return text
    }

    private func hearButton(_ title: String, stop: String, practice: Practice, pattern: BreathPattern) -> some View {
        let playing = hearing == practice
        return Button(playing ? String(localized: "Stop", comment: "Settings, Breath tones: stops the breath playing") : title, systemImage: playing ? "stop.fill" : "play.fill") {
            if playing { stopHearing() } else { play(pattern, as: practice) }
        }
        .accessibilityLabel(playing ? stop : title)
    }

    private func play(_ pattern: BreathPattern, as practice: Practice) {
        editing = nil
        let tones = tones
        hearingEnds?.cancel()
        guard let length = preview.playOnce({ rate in
            CueVoice.oneBreath(pattern: pattern, breath: nil, level: 0, tones: tones, sampleRate: rate)
        }) else {
            hearing = nil
            return
        }
        hearing = practice
        hearingEnds = Task {
            try? await Task.sleep(for: length)
            guard !Task.isCancelled else { return }
            hearing = nil
        }
    }

    private func stopHearing() {
        hearingEnds?.cancel()
        hearingEnds = nil
        hearing = nil
        preview.stopAll()
    }

    private func pitch(_ title: String, systemImage: String, value: Binding<Int>, end: End) -> some View {
        VStack(spacing: 4) {
            LabeledContent {
                HertzField(title: title, value: value, editing: $editing, end: end)
            } label: {
                Label(title, systemImage: systemImage)
            }
            // Even steps in pitch, so the low end is as easy to reach as the high one.
            Slider(value: Binding {
                log(Double(value.wrappedValue))
            } set: {
                value.wrappedValue = BreathTones.clamped(Int(exp($0).rounded()))
            }, in: log(Double(BreathTones.range.lowerBound))...log(Double(BreathTones.range.upperBound)))
            .accessibilityLabel(title)
            .accessibilityValue(BreathTones.label(value.wrappedValue))
        }
    }
}

/// A whole number of hertz, typed in. It takes effect when the typing is done, clamped to the range,
/// so a value on its way to being typed never plays or saves.
private struct HertzField: View {
    let title: String
    @Binding var value: Int
    var editing: FocusState<BreathTonesSection.End?>.Binding
    let end: BreathTonesSection.End
    @State private var text = ""

    var body: some View {
        HStack(spacing: 4) {
            TextField("Hz", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 64)
                .focused(editing, equals: end)
                .onSubmit(commit)
                .accessibilityLabel("\(title), in hertz")
            Text("Hz")
                .foregroundStyle(.secondary)
        }
        // On the field being typed in alone: a toolbar on the section lands on every row, one Done each.
        .toolbar {
            if editing.wrappedValue == end {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { editing.wrappedValue = nil }
                }
            }
        }
        .onAppear { text = String(value) }
        .onChange(of: value) { _, value in
            if editing.wrappedValue != end { text = String(value) }
        }
        .onChange(of: editing.wrappedValue) { old, new in
            if old == end, new != end { commit() }
        }
    }

    private func commit() {
        if let typed = Int(text.filter(\.isNumber)) { value = BreathTones.clamped(typed) }
        text = String(value)
    }
}

#Preview {
    PaletteForm { BreathTonesSection() }
}
