import SwiftUI

/// A paced practice's counts, at the top of its settings: the cyclic sigh's two, or box breathing's
/// four. Neither stops a choice, but each says when a timing works against calm.
struct BreathTimingSection: View {
    let mode: SessionMode
    @AppStorage(BoxTiming.storageKey) private var box = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sigh = SighTiming()

    var body: some View {
        switch mode {
        case .cyclicSigh: sighSection
        case .box:
            presetSection
            boxSection
        case .natural, .bodyScan, .lovingKindness, .openAwareness: EmptyView()
        }
    }

    private var sighSection: some View {
        Section {
            step("Breathe in", systemImage: "arrow.up", value: $sigh.inhale, range: SighTiming.inhaleRange)
                .changedMark(sigh.inhale != SighTiming().inhale)
            step("Breathe out", systemImage: "arrow.down", value: $sigh.exhale, range: SighTiming.exhaleRange)
                .changedMark(sigh.exhale != SighTiming().exhale)
            reset("Reset to \(SighTiming().inhale) in · \(SighTiming().exhale) out", disabled: sigh == SighTiming()) {
                sigh = SighTiming()
            }
        } header: {
            Text("Timing")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("A \(SighTiming.topUp) s sip of air tops up each inhale. One breath takes \(sigh.cycle) seconds, about \(perMinute(sigh.cycle)) a minute.")
                if sigh.exhaleIsShort {
                    TimingNote("The sigh calms through its long exhale. It works best when out lasts longer than both inhales together.")
                }
            }
        }
    }

    private var boxSection: some View {
        Section {
            step("Breathe in", systemImage: "arrow.up", value: $box.inhale, range: BoxTiming.breathRange)
                .changedMark(box.inhale != BoxTiming().inhale)
            step("Hold, full", systemImage: "pause", value: $box.holdIn, range: BoxTiming.holdRange)
                .changedMark(box.holdIn != BoxTiming().holdIn)
            step("Breathe out", systemImage: "arrow.down", value: $box.exhale, range: BoxTiming.breathRange)
                .changedMark(box.exhale != BoxTiming().exhale)
            step("Hold, empty", systemImage: "pause", value: $box.holdOut, range: BoxTiming.holdRange)
                .changedMark(box.holdOut != BoxTiming().holdOut)
        } header: {
            Text("Timing")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                let cycle = box.inhale + box.holdIn + box.exhale + box.holdOut
                Text("One breath takes \(cycle) seconds. A hold set to 0 is skipped.")
                if box.exhaleIsShort {
                    TimingNote("Out is shorter than in. A longer exhale tends to calm; a shorter one tends to rouse.")
                }
                if box.holdIsLong {
                    TimingNote("A hold longer than the breaths can leave you short of air. Shorten it if it feels like a strain.")
                }
            }
        }
    }

    /// Counts box breathing is often set to. Picking one sets the four counts below, which can then
    /// be changed: it stands in for a reset, since Box is the app's own counts.
    private var presetSection: some View {
        Section {
            ForEach(BoxPreset.allCases) { preset in
                Button {
                    withAnimation(Motion.respond) { box = preset.timing }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.title)
                                .foregroundStyle(.primary)
                            Text(preset.detail)
                                .font(.sans(.footnote))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Spacer()
                        if BoxPreset.matching(box) == preset {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.tint)
                                .fontWeight(.semibold)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(BoxPreset.matching(box) == preset ? .isSelected : [])
                .accessibilityHint("Sets the four counts below.")
            }
        } header: {
            Text("Presets")
        } footer: {
            Text("Each one sets the counts below, which you can then change.")
        }
    }

    private func perMinute(_ cycle: Int) -> String {
        (60 / Double(cycle)).formatted(.number.precision(.fractionLength(0...1)))
    }

    private func step(_ title: LocalizedStringKey, systemImage: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range) {
            LabeledContent {
                Text("\(value.wrappedValue) s").monospacedDigit()
            } label: {
                Label(title, systemImage: systemImage)
            }
        }
    }

    private func reset(_ title: LocalizedStringKey, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .disabled(disabled)
    }
}

/// A heads-up under a timing that may not do what the meditator wants. It never blocks the choice.
struct TimingNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Label(text, systemImage: "info.circle")
    }
}
