import SwiftUI

/// The four lengths every practice offers.
struct SitLengthsView: View {
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()

    var body: some View {
        PaletteForm {
            Section {
                ForEach(0..<SitLengths.count, id: \.self) { slot in
                    Stepper(value: $lengths[slot], in: SitLengths.range) {
                        LabeledContent("Length \(slot + 1)") {
                            Text(SitLengths.label(lengths[slot])).monospacedDigit()
                        }
                    }
                    .changedMark(lengths[slot] != SitLengths.standard[slot])
                }
                Button("Reset to \(SitLengths.standard.map(String.init).joined(separator: " · ")) min") {
                    lengths = SitLengths()
                }
                .disabled(lengths == SitLengths())
            } footer: {
                Text("Every practice offers these four lengths. Each practice also has a custom length of its own, set on its page just before you begin.")
            }
        }
        .navigationTitle("Sit lengths")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { SitLengthsView() }
}
