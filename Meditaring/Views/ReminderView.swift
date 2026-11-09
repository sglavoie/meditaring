import SwiftUI

/// The daily reminder: whether it comes, what it's linked to, and on which days at what time.
struct ReminderView: View {
    @AppStorage(DailyReminder.enabledKey) private var remindsDaily = false
    @AppStorage(DailyReminder.minutesKey) private var reminderMinutes = DailyReminder.defaultMinutes
    @AppStorage(DailyReminder.anchorKey) private var reminderAnchor = ReminderAnchor.none
    @AppStorage(DailyReminder.customRoutineKey) private var customRoutine = ""
    @AppStorage(ReminderWeek.storageKey) private var reminderWeek = ReminderWeek()
    /// The weekdays whose settings are open, 1 for Sunday through 7 for Saturday.
    @State private var openDays: Set<Int> = []
    @FocusState private var editingRoutine: Bool
    /// Set when the meditator said no to notifications, so the footer points to the Settings app.
    @State private var remindersDenied = false

    var body: some View {
        PaletteForm {
            reminderSection
        }
        .navigationTitle("Reminder")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var reminder: DailyReminder {
        DailyReminder(minutes: reminderMinutes, anchor: reminderAnchor, customRoutine: customRoutine, week: reminderWeek)
    }

    private var reminderSection: some View {
        Section {
            Toggle(isOn: Binding { remindsDaily && !remindersDenied } set: { on in
                withAnimation { remindsDaily = on }
                if on { askReminders() } else { Reminders.reschedule() }
            }) {
                Label("Daily reminder", systemImage: "bell")
            }
            if remindsDaily && !remindersDenied {
                Picker(selection: Binding { reminderAnchor } set: { anchor in
                    reminderAnchor = anchor
                    // A routine has a usual time, so the reminder moves there; it can still be set by hand.
                    if let usual = anchor.usualMinutes {
                        reminderMinutes = usual
                        reminderWeek.setAll(minutes: usual)
                    }
                    // Writing their own routine starts right away, unless it's already written.
                    if anchor == .custom, customRoutine.isEmpty { editingRoutine = true }
                    Reminders.reschedule()
                }) {
                    ForEach(ReminderAnchor.allCases) { Text($0.title).tag($0) }
                } label: {
                    Label("Linked to", systemImage: "link")
                }
                if reminderAnchor == .custom {
                    TextField("Your routine", text: Binding { customRoutine } set: {
                        customRoutine = String($0.prefix(DailyReminder.customRoutineLimit))
                    }, prompt: Text("after I walk the dog"))
                    .focused($editingRoutine)
                    .submitLabel(.done)
                    .textInputAutocapitalization(.never)
                    .accessibilityLabel("Your routine")
                }
                Picker(selection: Binding { reminderWeek.perDay } set: { perDay in
                    // The first time days are set one by one, they all start at the everyday time.
                    if perDay, UserDefaults.standard.object(forKey: ReminderWeek.storageKey) == nil {
                        reminderWeek.setAll(minutes: reminderMinutes)
                    }
                    withAnimation { reminderWeek.perDay = perDay }
                    Reminders.reschedule()
                }) {
                    Text("Every day").tag(false)
                    Text("Each day its own").tag(true)
                } label: {
                    Label("Days", systemImage: "calendar")
                }
                if reminderWeek.perDay {
                    ForEach(1...7, id: \.self) { weekday in
                        reminderDay(weekday)
                    }
                } else {
                    DatePicker(selection: Binding { reminder.time() } set: { time in
                        reminderMinutes = DailyReminder.minutes(of: time)
                        Reminders.reschedule()
                    }, displayedComponents: .hourAndMinute) {
                        Label("Time", systemImage: "clock")
                    }
                }
            }
        } footer: {
            Text(reminderFooter)
        }
        // Rescheduled once typing pauses, not on every letter.
        .task(id: customRoutine) {
            guard reminderAnchor == .custom, (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            Reminders.reschedule()
        }
        .task {
            let denied = await Reminders.isDenied()
            remindersDenied = remindsDaily && denied
        }
    }

    /// One day of the week, opening to its own switch and time.
    private func reminderDay(_ weekday: Int) -> some View {
        let day = reminderWeek[weekday]
        let name = Calendar.current.standaloneWeekdaySymbols[weekday - 1]
        return DisclosureGroup(isExpanded: Binding { openDays.contains(weekday) } set: { open in
            withAnimation {
                if open { openDays.insert(weekday) } else { openDays.remove(weekday) }
            }
        }) {
            Toggle("Remind me", isOn: Binding { day.isOn } set: { on in
                withAnimation { reminderWeek[weekday].isOn = on }
                Reminders.reschedule()
            })
            if day.isOn {
                DatePicker("Time", selection: Binding { DailyReminder.time(day.minutes) } set: { time in
                    reminderWeek[weekday].minutes = DailyReminder.minutes(of: time)
                    Reminders.reschedule()
                }, displayedComponents: .hourAndMinute)
            }
        } label: {
            LabeledContent(name) {
                Text(day.isOn ? DailyReminder.time(day.minutes).formatted(date: .omitted, time: .shortened) : "Off")
            }
        }
    }

    private func askReminders() {
        Task {
            let allowed = await Reminders.requestAccess()
            remindersDenied = !allowed
            if !allowed { remindsDaily = false }
            Reminders.reschedule()
        }
    }

    private var reminderFooter: String {
        if remindersDenied {
            return "Meditaring isn't allowed to send notifications. To allow it, open the Settings app, then Apps, then Meditaring, then Notifications."
        }
        let habit = "Linking the sit to something you already do every day, like your morning coffee or going to bed, helps it become a habit more than a bare alarm. Pick that moment under Linked to, or write your own with Something else, then set the time it usually happens."
        if remindsDaily, reminderAnchor == .custom, reminder.cue == nil {
            return "Write your routine as it would begin a sentence, like \u{201C}after I walk the dog\u{201D} or \u{201C}when the kids are asleep\u{201D}. The reminder opens with it. \(habit)"
        }
        let days = "Under Days, set one time for every day, or give each day its own time or leave it out."
        guard remindsDaily else {
            return "A gentle note once a day, on the days and at the times you choose. It never mentions streaks or missed days, and stays quiet on a day you've already sat. \(habit)"
        }
        guard reminderWeek.anyDayOn else {
            return "Every day is left out, so no reminder comes. Open a day and turn on Remind me to bring it back. \(days)"
        }
        return "It reads: \u{201C}\(reminder.nextBody(lastSitAt: Reminders.lastSitAt))\u{201D} The wording changes a little from day to day, and it stays quiet on a day you've already sat. \(days) \(habit)"
    }
}

#Preview {
    NavigationStack { ReminderView() }
}
