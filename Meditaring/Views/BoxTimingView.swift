import SwiftUI

/// Sets the four counts of box breathing.
struct BoxTimingView: View {
    @Binding var timing: BoxTiming
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    step("Breathe in", systemImage: "arrow.up", value: $timing.inhale, range: BoxTiming.breathRange)
                    step("Hold, full", systemImage: "pause", value: $timing.holdIn, range: BoxTiming.holdRange)
                    step("Breathe out", systemImage: "arrow.down", value: $timing.exhale, range: BoxTiming.breathRange)
                    step("Hold, empty", systemImage: "pause", value: $timing.holdOut, range: BoxTiming.holdRange)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("One breath takes \(cycle) seconds. A hold set to 0 is skipped.")
                        if timing.exhaleIsShort {
                            TimingNote("Out is shorter than in. A longer exhale tends to calm; a shorter one tends to rouse.")
                        }
                        if timing.holdIsLong {
                            TimingNote("A hold longer than the breaths can leave you short of air. Shorten it if it feels like a strain.")
                        }
                    }
                }
                Section {
                    Button("Reset to 4 · 4 · 4 · 4") { timing = BoxTiming() }
                        .disabled(timing == BoxTiming())
                }
            }
            .navigationTitle("Box timing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .presentationDetents([.medium, .large])
    }

    private var cycle: Int {
        timing.inhale + timing.holdIn + timing.exhale + timing.holdOut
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

#Preview {
    @Previewable @State var timing = BoxTiming()
    BoxTimingView(timing: $timing)
}
