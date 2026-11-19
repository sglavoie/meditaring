import SwiftUI

/// A practice's bell each minute, on a page of its own: the switch, then the bell to ring.
struct MinuteBellView: View {
    let mode: SessionMode
    @AppStorage private var minuteBells: Bool
    @AppStorage private var minuteBell: MinuteBell
    @State private var preview = SoundPreview()

    init(mode: SessionMode) {
        self.mode = mode
        _minuteBells = AppStorage(wrappedValue: false, SessionController.minuteBellKey(mode))
        _minuteBell = AppStorage(wrappedValue: MinuteBell.standard, MinuteBell.storageKey(mode))
    }

    var body: some View {
        PaletteForm {
            Section {
                Toggle(isOn: $minuteBells.animation()) {
                    Label("Bell each minute", systemImage: "bell")
                }
                .changedMark(minuteBells)
                .accessibilityHint("Rings a bell at every minute of the sit, or taps gently when sits are silent.")
                if minuteBells {
                    ForEach(MinuteBell.allCases) { bellChoice($0) }
                }
            } footer: {
                Text(footer)
            }
        }
        .navigationTitle("Bell each minute")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { preview.stopAll() }
    }

    private var footer: String {
        guard minuteBells else {
            return String(localized: "A bell can mark every whole minute from the first breath. A silent sit feels one soft tap instead.", comment: "Practice settings, Minute bell: the footer, with the minute bell off")
        }
        return String(localized: "The bell marks every whole minute from the first breath, softer than the closing bell. Tap one to hear it.", comment: "Practice settings, Minute bell: the footer, with the minute bell on")
    }

    private func bellChoice(_ bell: MinuteBell) -> some View {
        Button {
            minuteBell = bell
            preview.ring(bell)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(bell.title)
                        .foregroundStyle(.primary)
                    Text(bell.detail)
                        .font(.sans(.footnote))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if minuteBell == bell {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .changedMark(minuteBell == bell && bell != .standard)
        .accessibilityAddTraits(minuteBell == bell ? .isSelected : [])
        .accessibilityHint("Chooses this bell and plays it.")
    }
}

#Preview {
    NavigationStack { MinuteBellView(mode: .natural) }
}
