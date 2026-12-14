import SwiftUI

/// How long a paced practice guides the breath, in its settings under the breath cue: the whole
/// sit, or a guided start of a few minutes, its own length kept for when it's chosen again.
struct GuidedStartSection: View {
    @AppStorage private var guided: GuidedStart

    init(mode: SessionMode) {
        _guided = AppStorage(wrappedValue: GuidedStart(), GuidedStart.storageKey(mode))
    }

    var body: some View {
        Section {
            Picker(selection: $guided.choice.animation(Motion.change)) {
                ForEach(GuidedStart.Choice.allCases) { Text(title($0)).tag($0) }
            } label: {
                Label("Guide me for", systemImage: "wind")
            }
            .changedMark(guided.choice != .wholeSit)
            .accessibilityHint("After this long the breath cue fades away, and the rest of the sit is unpaced.")
            if guided.choice == .custom {
                Stepper(value: $guided.custom, in: GuidedStart.customRange) {
                    LabeledContent {
                        Text(SitLengths.label(guided.custom)).monospacedDigit()
                    } label: {
                        Label("Minutes guided", systemImage: "timer")
                    }
                }
            }
        } footer: {
            Text("Let the breath find its own rhythm after a little guidance. By then the breath cue and its light have faded away, and you breathe at your own pace until the bell. A sit no longer than this is guided throughout.")
        }
    }

    private func title(_ choice: GuidedStart.Choice) -> String {
        switch choice {
        case .wholeSit: String(localized: "Whole sit", comment: "Practice settings, Guide me for: the breath is guided for the whole sit")
        case .one, .three, .five: SitLengths.label(GuidedStart(choice).minutes ?? 0)
        case .custom: String(localized: "Custom", comment: "Practice settings, Guide me for: a length of the meditator's own, set below")
        }
    }
}
