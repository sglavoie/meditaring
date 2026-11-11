import SwiftData
import SwiftUI

/// The last sit, opened from the home screen: correct how many times you came back, or delete
/// a sit that began by mistake.
struct LastSitView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    let sit: Sit
    @State private var returns: Int
    @State private var note: String
    @State private var confirmingDelete = false

    init(sit: Sit) {
        self.sit = sit
        _returns = State(initialValue: sit.catchOffsets.count)
        _note = State(initialValue: sit.note)
    }

    private var changed: Bool {
        returns != sit.catchOffsets.count || SessionController.carvable(note) != sit.note
    }

    /// Returns can't come closer together than a catch allows.
    private var maxReturns: Int {
        max(sit.catchOffsets.count, Int(sit.sitSeconds / CatchLog().minimumSpacing))
    }

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    LabeledContent("Practice", value: sit.mode.title)
                    if let timing = sit.mode.storedTiming(sit.timing).flatMap(sit.mode.timingLabel) {
                        LabeledContent("Timing", value: timing)
                    }
                    LabeledContent("Started", value: sit.startedAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent {
                        Text(Format.sitLength(seconds: sit.sitSeconds))
                    } label: {
                        Text("Length")
                        if sit.extraSeconds >= 1 {
                            Text("Including \(Format.sitLength(seconds: sit.extraSeconds)) after the bell")
                        }
                    }
                }
                if Mood(stored: sit.moodBefore) != nil || Mood(stored: sit.moodAfter) != nil {
                    Section("How you felt") {
                        LabeledContent("Before", value: Mood(stored: sit.moodBefore)?.title ?? String(localized: "Not rated", comment: "Last sit, How you felt: no rating given"))
                        LabeledContent("After", value: Mood(stored: sit.moodAfter)?.title ?? String(localized: "Not rated", comment: "Last sit, How you felt: no rating given"))
                    }
                }
                if !sit.pauses.isEmpty {
                    Section {
                        ForEach(Array(sit.pauses.enumerated()), id: \.offset) { _, pause in
                            LabeledContent {
                                Text(Format.sitLength(seconds: pause.seconds))
                            } label: {
                                Text(pause.cause.title)
                                Text("After \(Format.sitLength(seconds: pause.offset)) of sitting")
                            }
                        }
                    } header: {
                        Text("Interruptions").fontDesign(.serif)
                    } footer: {
                        Text(Format.pauses(sit.pauses) ?? "")
                    }
                }
                Section {
                    Stepper(value: $returns, in: 0...maxReturns) {
                        Text(Format.count(returns, .return)).monospacedDigit()
                    }
                } header: {
                    Text("Times you came back").fontDesign(.serif)
                } footer: {
                    Text("Fix the count if a tap was missed or landed by accident. Returns you add are spread through the sit.")
                }
                Section {
                    TextField("A word or a line", text: $note)
                        .fontDesign(.serif)
                        .onChange(of: note) { _, text in
                            if text.count > SessionController.carvedLimit { note = String(text.prefix(SessionController.carvedLimit)) }
                        }
                } header: {
                    Text("Carved in the ring").fontDesign(.serif)
                } footer: {
                    Text("Shown when you tap this sit's ring on the tree, for as long as it stays in the sapwood.")
                }
                Section {
                    Button("Delete sit", role: .destructive) { confirmingDelete = true }
                } footer: {
                    Text("For a sit started by mistake. It and its ring are removed, and so is anything it saved to Apple Health.")
                }
            }
            .wrappingInlineTitle(String(localized: "Last sit", comment: "The last sit's sheet, to correct or delete it: its title, and the tree menu's button that opens it"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!changed)
                }
            }
            .confirmationDialog("Delete this sit?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete sit", role: .destructive, action: delete)
            } message: {
                Text("Its ring is removed from your tree. This can't be undone.")
            }
        }
    }

    private func save() {
        if returns != sit.catchOffsets.count {
            sit.catchOffsets = CatchLog.adjusted(sit.catchOffsets, to: returns, duration: sit.sitSeconds)
        }
        sit.note = SessionController.carvable(note)
        try? context.save()
        dismiss()
    }

    private func delete() {
        HealthSync.shared.remove(sitStartedAt: sit.startedAt)
        context.delete(sit)
        try? context.save()
        dismiss()
    }
}
