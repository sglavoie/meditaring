import SwiftData
import SwiftUI

/// App-wide settings, opened from the tree of all practice.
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
    @AppStorage(DailyReminder.enabledKey) private var remindsDaily = false
    @AppStorage(DailyReminder.minutesKey) private var reminderMinutes = DailyReminder.defaultMinutes
    @AppStorage(ReminderWeek.storageKey) private var reminderWeek = ReminderWeek()
    /// Set when the meditator said no to notifications, so the reminder row reads Off.
    @State private var remindersDenied = false

    var body: some View {
        NavigationStack {
            PaletteForm {
                Section {
                    NavigationLink {
                        WhyView()
                    } label: {
                        LabeledContent {
                            Text(Why.current(whys)?.text ?? "Not written")
                                .lineLimit(1)
                        } label: {
                            Label("Why you sit", systemImage: "quote.opening")
                        }
                    }
                } footer: {
                    Text("One line on why you meditate, in your own words, shown now and then as a sit begins. Each one you write is kept, and can be exported.")
                }
                planSection
                Section {
                    row("Practices", systemImage: "square.stack", value: practicesValue) { PracticesView() }
                    row("Sit lengths", systemImage: "timer", value: lengthsValue) { SitLengthsView() }
                    row("Sound & haptics", systemImage: "iphone.radiowaves.left.and.right",
                        value: SitCues(hapticsOnly: hapticsOnly, soundOnly: soundOnly).title) { SoundHapticsView() }
                    row("Reminder", systemImage: "bell", value: reminderValue) { ReminderView() }
                } footer: {
                    Text("Which practices you swipe between, the four lengths they all offer, how sits play and the return sound, and a gentle daily reminder.")
                }
                fineTuningSection
                Section {
                    row("Your sits", systemImage: SitStore.syncing && SitStore.hasAccount ? "checkmark.icloud" : "icloud.slash",
                        value: SitStore.syncing && SitStore.hasAccount ? "In iCloud" : "On this phone") {
                        YourSitsView(erased: {
                            dismiss()
                            startedOver()
                        })
                    }
                    row("About", systemImage: "info.circle", value: SiteLinks.version) { AboutView() }
                } footer: {
                    Text("Where your sits are kept, Apple Health, and starting over. Then support and the privacy policy.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .task {
            let denied = await Reminders.isDenied()
            remindersDenied = remindsDaily && denied
        }
    }

    /// A row that opens a page of its own, with what it's set to on the right, like iOS Settings.
    private func row<Destination: View>(_ title: String, systemImage: String, value: String,
                                        @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            LabeledContent {
                Text(value)
            } label: {
                Label(title, systemImage: systemImage)
            }
        }
    }

    private var practicesValue: String {
        let on = practices.ordered.filter { practices.isEnabled($0) }.count
        return "\(on) of \(practices.ordered.count) on"
    }

    /// The four lengths in short, like "3 · 5 · 10 · 15 min", with hours spelled as the steppers show them.
    private var lengthsValue: String {
        let all = (0..<SitLengths.count).map { lengths[$0] }
        guard all.allSatisfy({ $0 < 60 }) else { return all.map(SitLengths.label).joined(separator: " · ") }
        return all.map(String.init).joined(separator: " · ") + " min"
    }

    private var reminderValue: String {
        guard remindsDaily, !remindersDenied else { return "Off" }
        if reminderWeek.perDay { return reminderWeek.anyDayOn ? "Each day its own" : "No days" }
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
        } footer: {
            Text("Face down for silence, headphones, the breath tones, after the bell, the sit screen, how you feel, the app icon and the opening sound. Each is already set as most people like it.")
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
                } label: {
                    Label("Start the starting plan", systemImage: "leaf")
                }
            }
        } header: {
            Text("Starting plan").fontDesign(.serif)
        } footer: {
            Text("Five minutes a day for the first week, with a different practice to try each day. Then a little longer each week: \(StartingPlan.weekMinutes.dropFirst().map(String.init).joined(separator: ", then ")) minutes, with any practice. It moves on with the days you sit, not the calendar, so a day off simply waits. Today's sit is on the tree of all practice, ready to begin.")
        }
    }

    private func planStatus(since start: Date) -> String {
        let dates = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.map(\.startedAt)
        switch StartingPlan.today(sitDates: dates, startedAt: start) {
        case .complete: return "Complete"
        case .step(let step, _): return step.week == 1 ? "First week, day \(step.dayOfWeek)" : "Week \(step.week), day \(step.dayOfWeek)"
        }
    }
}

#Preview {
    SettingsView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
