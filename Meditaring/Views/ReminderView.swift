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
            .changedMark(remindsDaily && !remindersDenied)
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
                .changedMark(reminderAnchor != .none)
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
                .changedMark(reminderWeek.perDay)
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
                    .changedMark(reminderMinutes != DailyReminder.defaultMinutes)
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
            .changedMark(!day.isOn)
            if day.isOn {
                DatePicker("Time", selection: Binding { DailyReminder.time(day.minutes) } set: { time in
                    reminderWeek[weekday].minutes = DailyReminder.minutes(of: time)
                    Reminders.reschedule()
                }, displayedComponents: .hourAndMinute)
                .changedMark(day.minutes != DailyReminder.defaultMinutes)
            }
        } label: {
            // The day's own row carries the mark, so a changed day shows while it's closed.
            Group {
                LabeledContent(name) {
                    Text(day.isOn ? DailyReminder.time(day.minutes).formatted(date: .omitted, time: .shortened) : String(localized: "Off", comment: "A setting's value or choice: turned off, or none chosen"))
                }
            }
            .changedMark(!day.isOn || day.minutes != DailyReminder.defaultMinutes)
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
            return String(localized: "Meditaring isn't allowed to send notifications. To allow it, open the Settings app, then Apps, then Meditaring, then Notifications.", comment: "Settings, Reminder, the footer: notifications are turned off for the app")
        }
        let habit = String(localized: "Linking the sit to something you already do every day, like your morning coffee or going to bed, helps it become a habit more than a bare alarm. Pick that moment under Linked to, or write your own with Something else, then set the time it usually happens.", comment: "Settings, Reminder, the footer: why to link the reminder to a routine; 'Linked to' and 'Something else' name the controls above")
        if remindsDaily, reminderAnchor == .custom, reminder.cue == nil {
            return String(localized: "Write your routine as it would begin a sentence, like \u{201C}after I walk the dog\u{201D} or \u{201C}when the kids are asleep\u{201D}. The reminder opens with it. \(habit)", comment: "Settings, Reminder, the footer: the meditator chose to write their own routine but hasn't yet; then why to link the reminder to a routine")
        }
        let days = String(localized: "Under Days, set one time for every day, or give each day its own time or leave it out.", comment: "Settings, Reminder, the footer: how to set the days; 'Days' names the control above")
        guard remindsDaily else {
            return String(localized: "A gentle note once a day, on the days and at the times you choose. It never mentions streaks or missed days, and stays quiet on a day you've already sat. \(habit)", comment: "Settings, Reminder, the footer: the reminder is off; then why to link the reminder to a routine")
        }
        guard reminderWeek.anyDayOn else {
            return String(localized: "Every day is left out, so no reminder comes. Open a day and turn on Remind me to bring it back. \(days)", comment: "Settings, Reminder, the footer: every day left out; 'Remind me' names a day's switch; then how to set the days")
        }
        return String(localized: "It reads: \u{201C}\(reminder.nextBody(lastSitAt: Reminders.lastSitAt))\u{201D} The wording changes a little from day to day, and it stays quiet on a day you've already sat. \(days) \(habit)", comment: "Settings, Reminder, the footer: the next reminder's text, quoted; then how to set the days, and why to link the reminder to a routine")
    }
}

#Preview {
    NavigationStack { ReminderView() }
}
