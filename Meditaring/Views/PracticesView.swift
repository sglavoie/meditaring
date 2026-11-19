import SwiftUI

/// Which practices have a page, and in what order.
struct PracticesView: View {
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()

    var body: some View {
        PaletteForm {
            Section {
                ForEach(practices.ordered) { mode in
                    Toggle(isOn: binding(for: mode)) {
                        Label(practice: mode)
                    }
                    .disabled(!practices.canDisable(mode))
                    .changedMark(!practices.isEnabled(mode))
                }
                .onMove { practices.move(fromOffsets: $0, toOffset: $1) }
                if practices.hasCustomOrder {
                    Button("Reset order") { withAnimation { practices.resetOrder() } }
                }
            } footer: {
                Text("Touch and hold a practice, then drag it to change the order of the pages. A practice that's off has no page to swipe to. Its sits stay in the tree of all practice, and its own tree comes back when you turn it on again. One practice always stays on.")
            }
        }
        .navigationTitle("Practices")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(for mode: SessionMode) -> Binding<Bool> {
        Binding { practices.isEnabled(mode) } set: { practices.set(mode, enabled: $0) }
    }
}

#Preview {
    NavigationStack { PracticesView() }
}
