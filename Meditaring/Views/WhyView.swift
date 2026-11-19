import CoreTransferable
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Why the meditator sits, in their own words: written once, offered back now and then before a
/// sit, and kept over time, each rewriting beside the earlier ones.
struct WhyView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WhyEntry.writtenAt, order: .reverse) private var entries: [WhyEntry]
    @AppStorage(Why.showsKey) private var shows = true
    @State private var draft = ""
    @State private var writing = false
    @FocusState private var focused: Bool

    private var current: WhyEntry? { Why.current(entries) }
    private var earlier: [WhyEntry] { entries.filter { $0 !== current && !$0.text.isEmpty } }

    var body: some View {
        PaletteForm {
            Section {
                if let current, !writing {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\u{201C}\(current.text)\u{201D}", comment: "The meditator's own words, in the language's quotation marks: a carved word or a reason to sit")
                            .font(.serif(.title3, weight: .light))
                            .italic()
                        Text("Written \(current.writtenAt.formatted(date: .long, time: .omitted))")
                            .font(.sans(.footnote))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                    Button("Write it anew", systemImage: "pencil") { startWriting(from: current.text) }
                    Button("Clear it", systemImage: "xmark", role: .destructive, action: clear)
                } else {
                    TextField("Why you sit", text: $draft, prompt: Text("to meet my days a little more gently"),
                              axis: .vertical)
                        .focused($focused)
                        .submitLabel(.done)
                        .lineLimit(1...4)
                        // One line: Return keeps it rather than starting another.
                        .onChange(of: draft) { _, text in
                            if text.contains(where: \.isNewline) { save() } else if text.count > Why.limit {
                                draft = String(text.prefix(Why.limit))
                            }
                        }
                        .onSubmit(save)
                    HStack {
                        Button("Keep it", action: save)
                            .disabled(Why.clean(draft).isEmpty)
                        Spacer()
                        if current != nil {
                            Button("Cancel", role: .cancel) { withAnimation { writing = false } }
                        }
                    }
                    .buttonStyle(.borderless)
                }
            } header: {
                Text("Why you sit").sectionTitle()
            } footer: {
                Text(writingFooter)
            }
            if current != nil {
                Section {
                    Toggle(isOn: $shows) {
                        Label("Show it before a sit", systemImage: "quote.opening")
                    }
                    .changedMark(!shows)
                } footer: {
                    Text("It comes on the sit screen as the sit settles in: on your first sit after you write it, then every few days, never twice in a day. It fades after the first \(Int(Why.showsForSeconds)) seconds.")
                }
            }
            if !earlier.isEmpty {
                Section {
                    ForEach(earlier) { entry in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.text)
                            Text(entry.writtenAt.formatted(date: .long, time: .omitted))
                                .font(.sans(.footnote))
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .onDelete { offsets in
                        offsets.map { earlier[$0] }.forEach(context.delete)
                        try? context.save()
                    }
                } header: {
                    Text("Earlier").sectionTitle()
                } footer: {
                    Text("What you wrote before, newest first. Swipe one to delete it.")
                }
            }
            if !entries.isEmpty {
                Section {
                    ShareLink(item: WhyExport(text: WhyJournal(entries).text()),
                              preview: SharePreview(WhyJournal.fileName)) {
                        Label("Export your words", systemImage: "square.and.arrow.up")
                    }
                } footer: {
                    Text("Every line you've written, oldest first, each under its date, as a plain text file to save in Files, keep in Notes or send to yourself.")
                }
            }
        }
        .navigationTitle("Why you sit")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if current == nil { focused = true }
        }
    }

    private var writingFooter: String {
        if writing || current == nil {
            return String(localized: "One line, in your own words, on why you meditate. Your own reason carries more weight than anything the app could say. Writing it anew later keeps what you wrote before.", comment: "Settings, Why you sit: the footer under the line written, while writing, or before anything is written")
        }
        return String(localized: "Writing it anew keeps this one under Earlier. Within \(Int(Why.correctionSeconds / 60)) minutes of writing it, it corrects this one instead, as for a typo.", comment: "Settings, Why you sit: the footer under the line written, once written; 'Earlier' names the list below; some minutes, always more than one")
    }

    private func startWriting(from text: String) {
        draft = text
        withAnimation { writing = true }
        focused = true
    }

    /// No line in use until another is written; this one stays under Earlier, unless it was
    /// written moments ago.
    private func clear() {
        withAnimation { _ = Why.write("", entries: entries, context: context) }
    }

    private func save() {
        let text = Why.clean(draft)
        guard !text.isEmpty else { return }
        Why.write(text, entries: entries, context: context)
        draft = ""
        focused = false
        withAnimation { writing = false }
    }
}

/// The exported journal, shared as a plain text file.
struct WhyExport: Transferable {
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .plainText) { Data($0.text.utf8) }
            .suggestedFileName(WhyJournal.fileName)
    }
}

#Preview {
    NavigationStack { WhyView() }
        .modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
