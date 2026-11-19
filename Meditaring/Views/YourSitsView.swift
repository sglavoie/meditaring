import SwiftData
import SwiftUI

/// Where sits are kept and shared, iCloud and Apple Health, and erasing them to start over.
struct YourSitsView: View {
    @Environment(\.modelContext) private var context
    /// Called once everything has been erased, to close Settings.
    var erased: () -> Void = {}
    @State private var confirmingStartOver = false
    @State private var startOverFailed = false
    @Query(sort: \WhyEntry.writtenAt) private var whys: [WhyEntry]
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage(Mood.ratingsKey) private var ratesMood = Mood.ratingsDefault
    @AppStorage(HealthSync.mindfulKey) private var savesMindful = false
    @AppStorage(HealthSync.stateOfMindKey) private var savesStateOfMind = false
    /// Set when this build can't reach Health at all, like the dev variant.
    @State private var healthUnavailable = false
    /// Bumped after asking for access, so the footer reads the new answer.
    @State private var healthAsked = 0

    var body: some View {
        PaletteForm {
            Section {
                LabeledContent {
                    Text(iCloudStatus)
                } label: {
                    Label("iCloud", systemImage: SitStore.syncing && SitStore.hasAccount ? "checkmark.icloud" : "icloud.slash")
                }
            } footer: {
                Text(iCloudFooter)
            }
            if HealthSync.isAvailable {
                healthSection
            }
            exportSection
            startOverSection
        }
        .navigationTitle("Your sits")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var exportSection: some View {
        let snapshots = sits.map(\.snapshot)
        let lines = whys.map { WhyJournal.Line(writtenAt: $0.writtenAt, text: $0.text) }
        return Section {
            ShareLink(items: [SitExportFile(kind: .csv, sits: snapshots, whys: lines),
                              SitExportFile(kind: .json, sits: snapshots, whys: lines)]) { file in
                SharePreview(file.fileName)
            } label: {
                Label("Export your sits", systemImage: "square.and.arrow.up")
            }
            .disabled(sits.isEmpty)
        } footer: {
            Text(exportFooter)
        }
    }

    private var exportFooter: String {
        if sits.isEmpty {
            return String(localized: "Once you've sat, every sit can be saved here as a spreadsheet and as a complete copy.", comment: "Settings, Your sits: the export's footer, before any sit")
        }
        let count = Format.count(sits.count, .sit)
        return String(localized: "Shares \(count), oldest first, as a spreadsheet (CSV) and as a complete copy (JSON) that also holds your lines on why you sit, to save in Files or open in Numbers.", comment: "Settings, Your sits: the export's footer; how many sits go out, e.g. '12 sits'")
    }

    private var startOverSection: some View {
        Section {
            Button("Erase all sits\u{2026}", role: .destructive) { confirmingStartOver = true }
                .disabled(sits.isEmpty && whys.isEmpty && planStarted == 0)
                .confirmationDialog("Erase all sits?", isPresented: $confirmingStartOver, titleVisibility: .visible) {
                    Button("Erase sits", role: .destructive) { startOver(reasons: false) }
                    if !whys.isEmpty {
                        Button("Erase sits and why you sit", role: .destructive) { startOver(reasons: true) }
                    }
                } message: {
                    Text(startOverMessage)
                }
                .alert("Couldn't erase your sits", isPresented: $startOverFailed) {
                    Button("OK") {}
                } message: {
                    Text("Nothing was erased. Try again in a moment.")
                }
        } header: {
            Text("Start over").sectionTitle()
        } footer: {
            Text("Erases every sit and its ring, its stats and the starting plan, to begin again from nothing. Settings stay as they are.")
        }
    }

    private var startOverMessage: String {
        let count = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.count
        let rings = Format.count(count, .ring)
        return SitStore.syncing && SitStore.hasAccount
            ? String(localized: "Every tree loses its \(rings) on every iPhone signed in to your iCloud, and anything saved to Apple Health goes too. Your settings stay. This can't be undone.", comment: "Settings, Your sits: the Erase all sits alert's message, with iCloud on; how many rings go, e.g. '12 rings'")
            : String(localized: "Every tree loses its \(rings), and anything saved to Apple Health goes too. Your settings stay. This can't be undone.", comment: "Settings, Your sits: the Erase all sits alert's message; how many rings go, e.g. '12 rings'")
    }

    private func startOver(reasons: Bool) {
        do {
            try StartOver.erase(reasons: reasons, context: context)
        } catch {
            context.rollback()
            startOverFailed = true
            return
        }
        HealthSync.shared.removeAll()
        planStarted = 0
        erased()
    }

    private var healthSection: some View {
        Section {
            Toggle(isOn: Binding { savesMindful } set: { on in
                savesMindful = on
                if on { askHealth() }
            }) {
                Label("Mindful Minutes", systemImage: "heart")
            }
            .changedMark(savesMindful)
            Toggle(isOn: Binding { savesStateOfMind && ratesMood } set: { on in
                savesStateOfMind = on
                if on { askHealth() }
            }) {
                Label("Ratings as State of Mind", systemImage: "heart.text.square")
            }
            .disabled(!ratesMood)
            .changedMark(savesStateOfMind && ratesMood)
        } header: {
            Text("Apple Health").sectionTitle()
        } footer: {
            Text(healthFooter)
        }
    }

    private func askHealth() {
        Task {
            do {
                try await HealthSync.shared.requestAccess(stateOfMind: savesStateOfMind && ratesMood)
            } catch {
                healthUnavailable = true
                savesMindful = false
                savesStateOfMind = false
            }
            healthAsked += 1
        }
    }

    private var healthFooter: String {
        _ = healthAsked
        if healthUnavailable { return String(localized: "Apple Health isn't available in this build.", comment: "Settings, Your sits: Apple Health's footer: Health can't be used in this build") }
        let health = HealthSync.shared
        if (savesMindful && health.isDenied(HealthSync.mindfulType))
            || (savesStateOfMind && ratesMood && health.isDenied(HealthSync.stateOfMindType)) {
            return String(localized: "Meditaring isn't allowed to save this to Health. To allow it, open the Health app, tap your picture, then Apps, then Meditaring.", comment: "Settings, Your sits: Apple Health's footer: Health access was refused")
        }
        return String(localized: "Each sit you sit from now on is saved as Mindful Minutes, with its pauses left out, next to your sleep and heart rate variability. Ratings go to State of Mind as momentary emotions, one as the sit begins and one as it ends. Undoing or deleting a sit takes it out of Health too.", comment: "Settings, Your sits: Apple Health's footer: what is saved; Mindful Minutes and State of Mind are Apple Health's own names, as Health shows them in the language")
    }

    private var iCloudStatus: String {
        if !SitStore.syncing { return String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen") }
        return SitStore.hasAccount ? String(localized: "On", comment: "Settings, Your sits: iCloud backup's value: on") : String(localized: "Signed out", comment: "Settings, Your sits: iCloud backup's value: on, but no iCloud account signed in")
    }

    private var iCloudFooter: String {
        if !SitStore.syncing {
            return String(localized: "Sits are kept on this phone only.", comment: "Settings, Your sits: iCloud's footer: iCloud backup is off")
        }
        if !SitStore.hasAccount {
            return String(localized: "Sign in to iCloud in the Settings app to back up your sits. Until then they're kept on this phone only.", comment: "Settings, Your sits: iCloud's footer: no iCloud account signed in")
        }
        return String(localized: "Every sit is backed up to your iCloud and appears on each iPhone signed in to it, so a lost or new phone keeps your trees. Your settings come along too, apart from the reminder, Apple Health and those tied to this phone.", comment: "Settings, Your sits: iCloud's footer: iCloud backup is on; settings sync along with the sits")
    }
}

/// The sits, shared as a CSV for spreadsheets or a JSON file as a complete copy with the lines
/// on why you sit.
struct SitExportFile: Transferable {
    enum Kind { case csv, json }

    let kind: Kind
    let sits: [SitSnapshot]
    let whys: [WhyJournal.Line]

    var fileName: String { kind == .csv ? SitExport.csvFileName : SitExport.jsonFileName }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { Data(SitExport.csv($0.sits).utf8) }
            .suggestedFileName(SitExport.csvFileName)
            .exportingCondition { $0.kind == .csv }
        DataRepresentation(exportedContentType: .json) { SitExport.json($0.sits, whys: $0.whys) }
            .suggestedFileName(SitExport.jsonFileName)
            .exportingCondition { $0.kind == .json }
    }
}

#Preview {
    NavigationStack { YourSitsView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true) }
}
