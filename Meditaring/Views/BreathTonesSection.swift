import SwiftUI

/// The pitches the breath tones glide between, for the cyclic sigh and box breathing alike.
/// Each end has a slider for reaching it by ear and a field for typing an exact value in hertz,
/// and one breath of either practice can be heard with the meditator's own counts.
struct BreathTonesSection: View {
    @AppStorage(BreathTones.storageKey) private var tones = BreathTones()
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @State private var preview = SoundPreview()
    @FocusState private var editing: End?

    enum End: Hashable { case start, end }

    var body: some View {
        Section {
            pitch("Starts at", systemImage: "arrow.down.to.line", value: $tones.start, end: .start)
            pitch("Ends at", systemImage: "arrow.up.to.line", value: $tones.end, end: .end)
            Button("Hear a cyclic sigh", systemImage: "play.fill") { play(.cyclicSigh(sighTiming)) }
            Button("Hear a box breath", systemImage: "play.fill") { play(.box(boxTiming)) }
            Button("Reset to \(BreathTones.label(BreathTones().start)) \u{2192} \(BreathTones.label(BreathTones().end))") {
                tones = BreathTones()
            }
            .disabled(tones == BreathTones())
        } header: {
            Text("Breath tones")
        } footer: {
            Text(footer)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { editing = nil }
            }
        }
        .onDisappear { preview.stopAll() }
    }

    private var footer: String {
        var text = "For the cyclic sigh and box breathing, when their breath cue is Tones. The tone glides from the starting pitch up to the ending one as you breathe in, then back down as you breathe out. The top-up sip sounds a step above, and each hold rests where the breath left off. Any pitch from \(BreathTones.label(BreathTones.range.lowerBound)) to \(BreathTones.label(BreathTones.range.upperBound)) works."
        if tones.start == tones.end {
            text += " Both are the same now, so the tone keeps one pitch."
        } else if tones.start > tones.end {
            text += " The start is higher now, so the tone falls as you breathe in and rises as you breathe out."
        }
        if min(tones.start, tones.end) < 150 {
            text += " A phone's speaker barely plays below about 150 Hz; headphones carry the low notes."
        }
        return text
    }

    private func play(_ pattern: BreathPattern) {
        editing = nil
        let tones = tones
        preview.playOnce { rate in
            CueVoice.oneBreath(pattern: pattern, breath: nil, level: 0, tones: tones, sampleRate: rate)
        }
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
