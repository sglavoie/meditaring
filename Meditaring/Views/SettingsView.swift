import SwiftData
import SwiftUI

/// App-wide settings, opened from the gear on every page. Footers say only what the rows can't:
/// each row already names what it holds and shows what it's set to.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    /// Called once everything has been erased, after Settings closes.
    var startedOver: () -> Void = {}
    @Query(sort: \WhyEntry.writtenAt) private var whys: [WhyEntry]
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage("homePage") private var homePage = SessionMode.default.rawValue
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SitCues.soundOnlyKey) private var soundOnly = false
    @AppStorage(ReturnSound.storageKey) private var returnSound = ReturnSound.standard
    @AppStorage(DailyReminder.enabledKey) private var remindsDaily = false
    @AppStorage(DailyReminder.minutesKey) private var reminderMinutes = DailyReminder.defaultMinutes
    @AppStorage(ReminderWeek.storageKey) private var reminderWeek = ReminderWeek()
    /// Set when the meditator said no to notifications, so the reminder row reads Off.
    @State private var remindersDenied = false
    /// Set as a plan starts here with no reminder on, to offer one.
    @State private var offeringReminder = false
    /// What's changed on the pages these rows open, for their marks.
    @State private var watch = SettingsWatch()

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    NavigationLink {
                        WhyView()
                    } label: {
                        LabeledContent {
                            Text(Why.current(whys)?.text ?? String(localized: "Not written", comment: "Settings, Why you sit: no reason written yet"))
                                .lineLimit(1)
                        } label: {
                            Label("Why you sit", systemImage: "quote.opening")
                        }
                    }
                    .changedMark(changes.why)
                } footer: {
                    Text("One line on why you meditate, in your own words, shown now and then as a sit begins. Each one you write is kept, and can be exported.")
                }
                planSection
                Section {
                    row("Practices", systemImage: "square.stack", value: practicesValue, changed: changes.practices) { PracticesView() }
                    row("Sit lengths", systemImage: "timer", value: lengthsValue, changed: changes.sitLengths) { SitLengthsView() }
                    if Hardware.hasHaptics {
                        row("Sound & haptics", systemImage: "iphone.radiowaves.left.and.right",
                            value: SitCues(hapticsOnly: hapticsOnly, soundOnly: soundOnly).title, changed: changes.soundHaptics) { SoundHapticsView() }
                    } else {
                        // With nothing to feel, all that's left to choose is how a return sounds.
                        row("Return sound", systemImage: "speaker.wave.2", value: ReturnSound.playable(returnSound).title,
                            changed: ReturnSound.playable(returnSound) != .standard) { ReturnSoundPage() }
                    }
                    row("Reminder", systemImage: "bell", value: reminderValue, changed: changes.reminder && !remindersDenied) { ReminderView() }
                }
                fineTuningSection
                Section {
                    row("Your sits", systemImage: SitStore.syncing && SitStore.hasAccount ? "checkmark.icloud" : "icloud.slash",
                        value: SitStore.syncing && SitStore.hasAccount
                            ? String(localized: "In iCloud", comment: "Settings, a row's value: Your sits, backed up to iCloud")
                            : String(localized: "On this phone", comment: "Settings, a row's value: Your sits, kept on this phone only"),
                        changed: changes.yourSits) {
                        YourSitsView(erased: {
                            dismiss()
                            startedOver()
                        })
                    }
                    NavigationLink {
                        GesturesView()
                    } label: {
                        Label(String(localized: "Gestures", comment: "Settings: the row, and the page it opens, listing every gesture; also the guide's section on them"),
                              systemImage: "hand.tap")
                    }
                    row("About", systemImage: "info.circle", value: SiteLinks.version) { AboutView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .debugSettingsPage(depth: 0, debugPage)
        }
        .task {
            let denied = await Reminders.isDenied()
            remindersDenied = remindsDaily && denied
        }
        .sheet(isPresented: $offeringReminder, onDismiss: refreshDenied) {
            ReminderOfferSheet()
                .presentationDetents([.large])
        }
    }

    /// The pages MEDITARING_DEBUG_SETTINGS can open, by the names `scripts/settings-capture.sh` uses.
    private func debugPage(_ name: String) -> AnyView? {
        switch name {
        case "why": AnyView(WhyView())
        case "practices": AnyView(PracticesView())
        case "sitLengths": AnyView(SitLengthsView())
        case "soundHaptics": AnyView(SoundHapticsView())
        case "reminder": AnyView(ReminderView())
        case "fineTuning": AnyView(FineTuningView())
        case "yourSits": AnyView(YourSitsView())
        case "gestures": AnyView(GesturesView())
        case "about": AnyView(AboutView())
        default: nil
        }
    }

    private func refreshDenied() {
        Task {
            let denied = await Reminders.isDenied()
            remindersDenied = remindsDaily && denied
        }
    }

    private var changes: SettingChanges { watch.changes }

    /// A row that opens a page of its own, with what it's set to on the right, like iOS Settings,
    /// marked when something on that page differs from the app's own.
    private func row<Destination: View>(_ title: LocalizedStringKey, systemImage: String, value: String,
                                        changed: Bool = false,
                                        @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            LabeledContent {
                Text(value)
            } label: {
                Label(title, systemImage: systemImage)
            }
        }
        .changedMark(changed)
    }

    private var practicesValue: String {
        let on = practices.ordered.filter { practices.isEnabled($0) }.count
        return String(localized: "\(on) of \(practices.ordered.count) on", comment: "Settings, a row's value: Practices, how many are turned on, e.g. '4 of 6 on'")
    }

    /// The four lengths in short, like "3 · 5 · 10 · 15 min", with hours spelled as the steppers show them.
    private var lengthsValue: String {
        let all = (0..<SitLengths.count).map { lengths[$0] }
        guard all.allSatisfy({ $0 < 60 }) else { return all.map(SitLengths.label).joined(separator: " · ") }
        return String(localized: "\(all.map(String.init).joined(separator: " · ")) min", comment: "Settings, a row's value: Sit lengths, all under an hour, e.g. '3 · 5 · 10 · 15 min'")
    }

    private var reminderValue: String {
        guard remindsDaily, !remindersDenied else { return String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen") }
        if reminderWeek.perDay { return reminderWeek.anyDayOn ? String(localized: "Each day its own", comment: "Settings, a row's value: Reminder, each day set apart, with a time of its own") : String(localized: "No days", comment: "Settings, a row's value: Reminder, every day left out") }
        return DailyReminder.time(reminderMinutes).formatted(date: .omitted, time: .shortened)
    }

    /// The row that opens the finer settings on a page of their own.
    private var fineTuningSection: some View {
        Section {
            NavigationLink {
                FineTuningView()
            } label: {
                Label("Fine-tuning", systemImage: "slider.horizontal.3")
            }
            .changedMark(changes.fineTuning)
        } footer: {
            Text("Each is already set as most people like it.")
        }
    }
    private var planSection: some View {
        Section {
            if let start = StartingPlan.startDate(planStarted) {
                LabeledContent {
                    Text(planStatus(since: start))
                } label: {
                    Label("Starting plan", systemImage: "leaf")
                }
                Button("Leave the plan") { withAnimation { planStarted = 0 } }
            } else {
                Button {
                    withAnimation { planStarted = Date.now.timeIntervalSince1970 }
                    // Its card is on the tree of all practice, so that's where the app opens next.
                    homePage = TreeScope.all.storageKey
                    // A plan is kept by sitting most days, so a reminder is offered with it.
                    if !remindsDaily || remindersDenied { offeringReminder = true }
                } label: {
                    Label("Start the starting plan", systemImage: "leaf")
                }
            }
        } header: {
            Text("Starting plan").sectionTitle()
        } footer: {
            Text("Five minutes a day for the first week, with a different practice to try each day. Then a little longer each week: \(laterWeeks) minutes, with any practice. It moves on with the days you sit, not the calendar, so a day off simply waits. Today's sit is on the tree of all practice, ready to begin.")
        }
    }

    /// The minutes of each week after the first, "10, then 15, then 20".
    private var laterWeeks: String {
        let weeks = StartingPlan.weekMinutes.dropFirst().map(String.init)
        return weeks.dropFirst().reduce(weeks.first ?? "") {
            String(localized: "\($0), then \($1)", comment: "Settings, Starting plan's footer: one week's minutes after another, building '10, then 15, then 20'")
        }
    }

    private func planStatus(since start: Date) -> String {
        let dates = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.map(\.startedAt)
        switch StartingPlan.today(sitDates: dates, startedAt: start) {
        case .complete: return String(localized: "Complete", comment: "Settings, Starting plan: every day of the plan has been sat")
        case .step(let step, _):
            return step.week == 1
                ? String(localized: "First week, day \(step.dayOfWeek)", comment: "Settings, Starting plan: where the plan stands, in its first week")
                : String(localized: "Week \(step.week), day \(step.dayOfWeek)", comment: "Settings, Starting plan: where the plan stands, e.g. 'Week 2, day 3'")
        }
    }
}

#Preview {
    SettingsView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
