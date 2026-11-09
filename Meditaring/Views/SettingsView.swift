import SwiftData
import SwiftUI

/// App-wide settings, opened from the tree of all practice.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    /// Called once everything has been erased, after Settings closes.
    var startedOver: () -> Void = {}
    @State private var confirmingStartOver = false
    @State private var startOverFailed = false
    @Query(sort: \WhyEntry.writtenAt) private var whys: [WhyEntry]
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage("homePage") private var homePage = SessionMode.default.rawValue
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SitCues.soundOnlyKey) private var soundOnly = false
    @AppStorage(SessionController.keepSittingKey) private var keepSitting = false
    @AppStorage(SessionController.faceDownSilencesKey) private var faceDownSilences = true
    @AppStorage(SpatialSound.key) private var spatial = SpatialSound.defaultOn
    @AppStorage(SpatialSound.followsHeadKey) private var followsHead = false
    /// Set when motion was refused, so the footer points to the Settings app.
    @State private var motionDenied = false
    @AppStorage(SitTextBrightness.showHintKey) private var showHint = true
    @AppStorage(SitTextBrightness.dimKey) private var dims = true
    @AppStorage(SitTextBrightness.levelKey) private var level = SitTextBrightness.defaultLevel
    @AppStorage(BreathLight.key) private var breathLight = BreathLight.defaultOn
    @AppStorage(SeasonalIcon.key) private var iconFollowsSeasons = false
    @AppStorage(LaunchSound.key) private var launchSound = LaunchSound.defaultOn
    /// Whether the finer settings are open. Remembered, so someone who tunes them keeps them in reach.
    @AppStorage("settingsFineTuningOpen") private var fineTuningOpen = false
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()
    @AppStorage(Mood.ratingsKey) private var ratesMood = Mood.ratingsDefault
    @AppStorage(HealthSync.mindfulKey) private var savesMindful = false
    @AppStorage(HealthSync.stateOfMindKey) private var savesStateOfMind = false
    /// Set when this build can't reach Health at all, like the dev variant.
    @State private var healthUnavailable = false
    /// Bumped after asking for access, so the footer reads the new answer.
    @State private var healthAsked = 0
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

    /// The three ways a sit can carry its cues, kept as two switches that are never both on.
    private var cues: Binding<SitCues> {
        Binding {
            SitCues(hapticsOnly: hapticsOnly, soundOnly: soundOnly)
        } set: {
            hapticsOnly = $0.isHapticsOnly
            soundOnly = $0.isSoundOnly
        }
    }

    /// Placing the sounds around the listener, and keeping them still as the head turns.
    private var headphonesSection: some View {
        Section {
            Toggle(isOn: $spatial.animation()) {
                Label("Place sounds around you", systemImage: "person.wave.2")
            }
            if spatial {
                Toggle(isOn: Binding { followsHead && !motionDenied } set: { on in
                    guard on else { return followsHead = false }
                    HeadTracker.requestAccess { allowed in
                        motionDenied = !allowed
                        followsHead = allowed
                    }
                }) {
                    Label("Keep them still as you turn", systemImage: "airpods")
                }
            }
        } header: {
            Text("Headphones").fontDesign(.serif)
        } footer: {
            Text("With headphones, a sit's sounds sit around you instead of inside your head: the breath just in front, the voice beside it, the bells ahead and to the right, a return close by on the left, and a singing bowl behind you. The phone's speaker plays the sit as before.\(spatial ? "\n\nWith AirPods that follow your head, the sounds can also stay where they are in the room when you turn. This asks to use motion, once." : "")\(motionDenied ? " Motion is turned off for Meditaring: allow it in the Settings app, under Privacy & Security, Motion & Fitness." : "")")
        }
        .onAppear { motionDenied = SpatialSound.motionRefused }
    }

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
                    ForEach(practices.ordered) { mode in
                        Toggle(isOn: binding(for: mode)) {
                            Label(mode.title, systemImage: mode.symbol)
                        }
                        .disabled(!practices.canDisable(mode))
                    }
                    .onMove { practices.move(fromOffsets: $0, toOffset: $1) }
                    if practices.hasCustomOrder {
                        Button("Reset order") { withAnimation { practices.resetOrder() } }
                    }
                } header: {
                    Text("Practices").fontDesign(.serif)
                } footer: {
                    Text("Touch and hold a practice, then drag it to change the order of the pages. A practice that's off has no page to swipe to. Its sits stay in the tree of all practice, and its own tree comes back when you turn it on again. One practice always stays on.")
                }
                Section {
                    ForEach(0..<SitLengths.count, id: \.self) { slot in
                        Stepper(value: $lengths[slot], in: SitLengths.range) {
                            LabeledContent("Length \(slot + 1)") {
                                Text(SitLengths.label(lengths[slot])).monospacedDigit()
                            }
                        }
                    }
                    Button("Reset to \(SitLengths.standard.map(String.init).joined(separator: " · ")) min") {
                        lengths = SitLengths()
                    }
                    .disabled(lengths == SitLengths())
                } header: {
                    Text("Sit lengths").fontDesign(.serif)
                } footer: {
                    Text("Every practice offers these four lengths. Each practice also has a custom length of its own, set on its page just before you begin.")
                }
                Section {
                    Picker(selection: cues) {
                        ForEach(SitCues.allCases) { Text($0.title).tag($0) }
                    } label: {
                        Label("Sits play", systemImage: "iphone.radiowaves.left.and.right")
                    }
                } header: {
                    Text("Cues").fontDesign(.serif)
                } footer: {
                    Text("Sound and haptics plays each sit aloud and taps the breath under it. Sound only leaves those taps out, and the ones for pausing and carrying on, so nothing is felt but a Vibration return. Haptics only makes every sit silent: no tones, chime or bell. The phone taps the breath, each return, and three firm taps when the time is up. Haptics need the screen on, so keep the phone unlocked during a sit.")
                }
                ReturnSoundSection()
                reminderSection
                if HealthSync.isAvailable {
                    healthSection
                }
                fineTuningSection
                if fineTuningOpen {
                    fineTuning
                }
                Section {
                    LabeledContent {
                        Text(iCloudStatus)
                    } label: {
                        Label("iCloud", systemImage: SitStore.syncing && SitStore.hasAccount ? "checkmark.icloud" : "icloud.slash")
                    }
                } header: {
                    Text("Your sits").fontDesign(.serif)
                } footer: {
                    Text(iCloudFooter)
                }
                startOverSection
                aboutSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    /// The row that opens and closes the finer settings, like a disclosure group.
    private var fineTuningSection: some View {
        Section {
            Button {
                withAnimation(.easeInOut(duration: 0.3)) { fineTuningOpen.toggle() }
            } label: {
                HStack {
                    Label("Fine-tuning", systemImage: "slider.horizontal.3")
                        .foregroundStyle(Color.primary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(fineTuningOpen ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .accessibilityValue(fineTuningOpen ? "Open" : "Closed")
            .accessibilityHint(fineTuningOpen ? "Hides the finer settings." : "Shows the finer settings.")
        } footer: {
            if !fineTuningOpen {
                Text("Face down for silence, headphones, the breath tones, after the bell, the sit screen, how you feel, the app icon and the opening sound. Each is already set as most people like it.")
            }
        }
    }

    /// Everything that's already set as most people like it, kept out of the way until asked for.
    @ViewBuilder
    private var fineTuning: some View {
        Section {
            Toggle(isOn: $faceDownSilences) {
                Label("Face down for silence", systemImage: "iphone.slash")
            }
            .disabled(hapticsOnly)
        } header: {
            Text("Face down").fontDesign(.serif)
        } footer: {
            Text("Lets a sit go silent while the phone lies face down, with two soft taps to say so, and haptics carry it on, even when it plays sound only. Screen taps don't count then, but a headset press does. Turn it back up and the sound returns mid-breath. It goes by the motion sensor, not light, so it works the same in a dark room.")
        }
        headphonesSection
        BreathTonesSection()
        Section {
            Toggle(isOn: $keepSitting) {
                Label("Keep sitting after the bell", systemImage: "hourglass")
            }
        } header: {
            Text("When time is up").fontDesign(.serif)
        } footer: {
            Text("The bell still rings, then the sit carries on unpaced for as long as you like: the cues stop and you breathe naturally. After a cyclic sigh or box breathing, this is a good way to sit longer than the breathwork itself. Taps still mark returns. To end it, tap with two fingers, then End sit. The extra time is counted in the sit and grows its ring. A sit carries on for up to \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, then ends on its own and is kept.")
        }
        Section {
            SitScreenText(
                prompt: "in through the nose",
                showHint: showHint,
                promptOpacity: restingPrompt,
                hintOpacity: dims ? SitTextBrightness.hint(forPrompt: level) : SitTextBrightness.brightHint
            )
            .overlay {
                if breathLight {
                    BreathGlowPreview()
                        .transition(.opacity)
                }
            }
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .listRowInsets(EdgeInsets())
            .accessibilityElement()
            .accessibilityLabel("Preview of the sit screen")
            Toggle(isOn: $showHint) {
                Label("Show tap hint", systemImage: "hand.tap")
            }
            Toggle(isOn: $breathLight.animation()) {
                Label("Breath light", systemImage: "sun.haze")
            }
            Toggle(isOn: $dims.animation()) {
                Label("Dim text during a sit", systemImage: "moon")
            }
            if dims {
                HStack {
                    Image(systemName: "sun.min")
                        .foregroundStyle(.secondary)
                    Slider(value: $level, in: SitTextBrightness.levelRange)
                        .accessibilityLabel("Dimmed text brightness")
                    Image(systemName: "sun.max")
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Sit screen").fontDesign(.serif)
        } footer: {
            Text("The preview shows the screen as it looks for most of a sit. The text starts bright for the first \(Int(SitTextBrightness.brightSeconds)) seconds, then fades to the level set here. Turn dimming off if your screen is already dim. The tap hint (\"Tap anywhere… Two-finger tap to pause\") goes on its own after \(SitTextBrightness.hintRetiresAfter) sits; turn it back on here if you'd like it.\n\nBreath light, shown breathing in the preview, fills the screen with a soft warm glow on each inhale and lets it ebb on each exhale, for the cyclic sigh and box breathing. In a dim room it shows through closed eyelids, so the breath can be followed without a sound. It goes dark while the phone lies face down.")
        }
        Section {
            Toggle(isOn: $iconFollowsSeasons) {
                Label("Follow the seasons", systemImage: "leaf")
            }
            .onChange(of: iconFollowsSeasons) { _, follows in SeasonalIcon.apply(following: follows) }
        } header: {
            Text("App icon").fontDesign(.serif)
        } footer: {
            Text("The icon changes with the seasons where you are: a green night in spring, a warm one in summer, the ring turned amber in autumn and frosted in winter. iOS says so each time it changes.")
        }
        Section {
            Toggle(isOn: $ratesMood) {
                Label("Rate how you feel", systemImage: "face.smiling")
            }
        } header: {
            Text("How you feel").fontDesign(.serif)
        } footer: {
            Text("Before each sit, one tap says how you feel, from very unpleasant to very pleasant, and that tap begins it. Its summary asks again. The stats then show how your feelings change over each practice. Either rating can be skipped.")
        }
        Section {
            Toggle(isOn: $launchSound) {
                Label("Opening sound", systemImage: "drop")
            }
        } header: {
            Text("Opening").fontDesign(.serif)
        } footer: {
            Text("As the app opens, the drop is heard landing in still water and a soft low C ripples out from it. It stays quiet with the phone on silent, over other audio, and with Haptics only.")
        }
    }

    /// The support page and privacy policy, which App Review asks to be reachable from inside the app.
    private var aboutSection: some View {
        Section {
            Link(destination: SiteLinks.support) {
                Label("Support", systemImage: "questionmark.circle")
            }
            Link(destination: SiteLinks.privacy) {
                Label("Privacy Policy", systemImage: "hand.raised")
            }
        } header: {
            Text("About")
        } footer: {
            Text("Meditaring \(SiteLinks.version). Questions and bug reports are welcome on the support page.")
        }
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
            Text("Start over").fontDesign(.serif)
        } footer: {
            Text("Erases every sit and its ring, its stats and the starting plan, to begin again from nothing. Settings stay as they are.")
        }
    }

    private var startOverMessage: String {
        let count = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.count
        let rings = count == 1 ? "1 ring" : "\(count) rings"
        let iCloud = SitStore.syncing && SitStore.hasAccount ? " on every iPhone signed in to your iCloud" : ""
        return "Every tree loses its \(rings)\(iCloud), and anything saved to Apple Health goes too. Your settings stay. This can't be undone."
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
        dismiss()
        startedOver()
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
        } header: {
            Text("Reminder").fontDesign(.serif)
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

    private var healthSection: some View {
        Section {
            Toggle(isOn: Binding { savesMindful } set: { on in
                savesMindful = on
                if on { askHealth() }
            }) {
                Label("Mindful Minutes", systemImage: "heart")
            }
            Toggle(isOn: Binding { savesStateOfMind && ratesMood } set: { on in
                savesStateOfMind = on
                if on { askHealth() }
            }) {
                Label("Ratings as State of Mind", systemImage: "heart.text.square")
            }
            .disabled(!ratesMood)
        } header: {
            Text("Apple Health").fontDesign(.serif)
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
        if healthUnavailable { return "Apple Health isn't available in this build." }
        let health = HealthSync.shared
        if (savesMindful && health.isDenied(HealthSync.mindfulType))
            || (savesStateOfMind && ratesMood && health.isDenied(HealthSync.stateOfMindType)) {
            return "Meditaring isn't allowed to save this to Health. To allow it, open the Health app, tap your picture, then Apps, then Meditaring."
        }
        return "Each sit you sit from now on is saved as Mindful Minutes, with its pauses left out, next to your sleep and heart rate variability. Ratings go to State of Mind as momentary emotions, one as the sit begins and one as it ends. Undoing or deleting a sit takes it out of Health too."
    }

    private var iCloudStatus: String {
        if !SitStore.syncing { return "Off" }
        return SitStore.hasAccount ? "On" : "Signed out"
    }

    private var iCloudFooter: String {
        if !SitStore.syncing {
            return "Sits are kept on this phone only."
        }
        if !SitStore.hasAccount {
            return "Sign in to iCloud in the Settings app to back up your sits. Until then they're kept on this phone only."
        }
        return "Every sit is backed up to your iCloud and appears on each iPhone signed in to it, so a lost or new phone keeps your trees. Settings stay on each phone."
    }

    private var restingPrompt: Double {
        dims ? level : SitTextBrightness.brightPrompt
    }

    private func binding(for mode: SessionMode) -> Binding<Bool> {
        Binding { practices.isEnabled(mode) } set: { practices.set(mode, enabled: $0) }
    }
}

#Preview {
    SettingsView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
