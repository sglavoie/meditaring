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
    @State private var choosingCopy = false
    /// What the chosen copy would add, waiting to be confirmed.
    @State private var restorePlan: SitImport.Plan?
    @State private var restoreProblem: RestoreProblem?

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
            restoreSection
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

    private var restoreSection: some View {
        Section {
            Button {
                choosingCopy = true
            } label: {
                Label("Restore from a copy\u{2026}", systemImage: "square.and.arrow.down")
            }
            .fileImporter(isPresented: $choosingCopy, allowedContentTypes: [.json]) { result in
                if case .success(let url) = result { read(url) }
            }
            .confirmationDialog("Restore from this copy?", isPresented: Binding { restorePlan != nil } set: { if !$0 { restorePlan = nil } },
                                titleVisibility: .visible, presenting: restorePlan) { plan in
                Button("Restore") { restore(plan) }
            } message: { plan in
                Text(restoreMessage(plan))
            }
            .alert(restoreProblem?.title ?? "", isPresented: Binding { restoreProblem != nil } set: { if !$0 { restoreProblem = nil } },
                   presenting: restoreProblem) { _ in
                Button("OK") {}
            } message: { problem in
                Text(problem.message)
            }
        } footer: {
            Text("Adds back the sits and the lines on why you sit from a complete copy (JSON) exported earlier. Sits already here stay as they are, and nothing is taken away.")
        }
    }

    private func read(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            restoreProblem = .unreadableFile
            return
        }
        do {
            let copy = try SitImport.read(data)
            let lines = whys.map { WhyJournal.Line(writtenAt: $0.writtenAt, text: $0.text) }
            let plan = SitImport.plan(copy, sits: sits.map(\.snapshot), whys: lines)
            if plan.addsNothing { restoreProblem = .nothingNew } else { restorePlan = plan }
        } catch {
            restoreProblem = .copy(error)
        }
    }

    private func restore(_ plan: SitImport.Plan) {
        do {
            try SitImport.restore(plan, context: context)
        } catch {
            context.rollback()
            restoreProblem = .notSaved
        }
    }

    private func restoreMessage(_ plan: SitImport.Plan) -> String {
        var parts: [String] = []
        if !plan.sits.isEmpty {
            let count = Format.count(plan.sits.count, .sit)
            parts.append(String(localized: "Adds \(count) to your trees.", comment: "Settings, Your sits: the Restore from this copy alert; how many sits the copy adds, e.g. '12 sits'"))
        }
        if !plan.whys.isEmpty {
            parts.append(plan.sits.isEmpty
                ? String(localized: "Adds the lines on why you sit that aren't here yet.", comment: "Settings, Your sits: the Restore from this copy alert, when the copy adds no sits, only lines on why you sit")
                : String(localized: "The lines on why you sit that aren't here yet come back too.", comment: "Settings, Your sits: the Restore from this copy alert, after how many sits it adds"))
        }
        if plan.sitsAlreadyHere > 0 {
            let count = Format.count(plan.sitsAlreadyHere, .sit)
            parts.append(String(localized: "What's already here stays as it is: \(count).", comment: "Settings, Your sits: the Restore from this copy alert; how many of the copy's sits are here already and left alone, e.g. '3 sits'"))
        }
        return parts.joined(separator: " ")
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

/// Why a copy chosen to restore added nothing.
private enum RestoreProblem {
    case unreadableFile
    case copy(SitImport.Failure)
    case nothingNew
    case notSaved

    var title: String {
        if case .nothingNew = self {
            return String(localized: "Everything in this copy is already here", comment: "Settings, Your sits: alert title after choosing a copy to restore that adds nothing")
        }
        return String(localized: "Couldn't restore this copy", comment: "Settings, Your sits: alert title when a copy can't be restored")
    }

    var message: String {
        switch self {
        case .unreadableFile:
            String(localized: "The file couldn't be opened. Nothing was added.", comment: "Settings, Your sits: Couldn't restore this copy: the chosen file can't be read")
        case .copy(.notACopy):
            String(localized: "This isn't a complete copy from Meditaring. Choose the JSON file that Export your sits saved: the spreadsheet (CSV) can't be restored.", comment: "Settings, Your sits: Couldn't restore this copy: the file isn't Meditaring's JSON export; 'Export your sits' is the export button's title")
        case .copy(.newer):
            String(localized: "This copy was made by a later version of Meditaring. Update the app, then try again. Nothing was added.", comment: "Settings, Your sits: Couldn't restore this copy: the file comes from a newer app version")
        case .copy(.damaged):
            String(localized: "Part of this copy can't be read, so nothing was added.", comment: "Settings, Your sits: Couldn't restore this copy: a value in the file isn't valid")
        case .nothingNew:
            String(localized: "Every sit and line on why you sit in it is here already. Nothing was added.", comment: "Settings, Your sits: Everything in this copy is already here: the alert's message")
        case .notSaved:
            String(localized: "Nothing was added. Try again in a moment.", comment: "Settings, Your sits: Couldn't restore this copy: saving failed")
        }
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
