import SwiftUI

/// Sets the two counts of a cyclic sigh: the first inhale and the long exhale.
struct SighTimingView: View {
    @Binding var timing: SighTiming
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    step("Breathe in", systemImage: "arrow.up", value: $timing.inhale, range: SighTiming.inhaleRange)
                    step("Breathe out", systemImage: "arrow.down", value: $timing.exhale, range: SighTiming.exhaleRange)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("A \(SighTiming.topUp) s sip of air tops up each inhale. One breath takes \(timing.cycle) seconds, about \(perMinute) a minute.")
                        if timing.exhaleIsShort {
                            TimingNote("The sigh calms through its long exhale. It works best when out lasts longer than both inhales together.")
                        }
                    }
                }
                Section {
                    Button("Reset to \(SighTiming().inhale) in · \(SighTiming().exhale) out") { timing = SighTiming() }
                        .disabled(timing == SighTiming())
                }
            }
            .navigationTitle("Sigh timing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .presentationDetents([.medium, .large])
    }

    private var perMinute: String {
        (60 / Double(timing.cycle)).formatted(.number.precision(.fractionLength(0...1)))
    }

    private func step(_ title: String, systemImage: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Stepper(value: value, in: range) {
            LabeledContent {
                Text("\(value.wrappedValue) s").monospacedDigit()
            } label: {
                Label(title, systemImage: systemImage)
            }
        }
    }
}

/// A heads-up under a timing that may not do what the meditator wants. It never blocks the choice.
struct TimingNote: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Label(text, systemImage: "info.circle")
    }
}

#Preview {
    @Previewable @State var timing = SighTiming()
    SighTimingView(timing: $timing)
}
