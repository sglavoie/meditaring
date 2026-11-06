import SwiftData
import SwiftUI

/// Which tree a home page shows: every sit, or the sits of one mode.
enum TreeScope: Hashable, Identifiable {
    case all
    case mode(SessionMode)

    /// The tree of all practice first, then one page per practice that's on.
    static func pages(for practices: PracticeSet) -> [TreeScope] {
        [.all] + practices.enabled.map(TreeScope.mode)
    }

    var mode: SessionMode? {
        if case .mode(let mode) = self { mode } else { nil }
    }

    var title: String { mode?.title ?? "All practice" }

    var id: String { storageKey }

    /// For `@AppStorage`, which can't hold an enum with associated values.
    var storageKey: String { mode?.rawValue ?? "all" }

    /// A practice that's off has no page, so it opens on the tree of all practice instead.
    init(storageKey: String, practices: PracticeSet = PracticeSet()) {
        self = SessionMode(rawValue: storageKey).map(TreeScope.mode) ?? (storageKey == "all" ? .all : .mode(.default))
        if let mode, !practices.isEnabled(mode) { self = .all }
    }
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @Query(sort: \WhyEntry.writtenAt) private var whys: [WhyEntry]
    @State private var session = SessionController()
    @State private var guide: GuideTopic?
    @State private var showingSettings = false
    @State private var editingSit: Sit?
    /// Whether a practice's breath timing is being set, from its page.
    @State private var editingTiming = false
    /// The practice whose own settings are open, if any.
    @State private var practiceSettings: SessionMode?
    /// The tree whose stats are open, if any.
    @State private var statsScope: TreeScope?
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SessionController.keepSittingKey) private var keepSitting = false
    @AppStorage(SessionController.faceDownSilencesKey) private var faceDownSilences = true
    @AppStorage(Mood.ratingsKey) private var ratesMood = false
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage(StartingPlan.introSeenKey) private var introSeen = false
    /// The introduction, which opens on its own before a first sit.
    @State private var showingIntro = false
    /// The app opens on the page last used, the default mode the first time.
    @AppStorage("homePage") private var page = SessionMode.default.rawValue

    private var scope: Binding<TreeScope> {
        Binding { TreeScope(storageKey: page, practices: practices) } set: { page = $0.storageKey }
    }

    /// The latest sit that grew a ring, which can be corrected or deleted.
    private var lastSit: Sit? {
        sits.last { $0.sitSeconds >= Sit.minimumSeconds }
    }

    /// A fresh-start greeting after several days without a sit, on every page until the next one.
    /// Worked out again whenever the app comes to the front, so it follows the calendar.
    private var welcome: String? {
        _ = scenePhase
        return Welcome.line(lastSitAt: lastSit?.startedAt)
    }

    /// Today's day of the starting plan, if one is under way. Follows the calendar like `welcome`.
    private var planToday: StartingPlan.Today? {
        _ = scenePhase
        guard let start = StartingPlan.startDate(planStarted) else { return nil }
        let dates = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.map(\.startedAt)
        return StartingPlan.today(sitDates: dates, startedAt: start)
    }

    /// Shaking offers to undo or redo only from the trees themselves, with nothing open over them.
    private var canOfferUndo: Bool {
        !session.isPresented && guide == nil && !showingSettings && editingSit == nil && !editingTiming
            && statsScope == nil && practiceSettings == nil && !showingIntro
    }

    var body: some View {
        NavigationStack {
            TabView(selection: scope) {
                ForEach(TreeScope.pages(for: practices), id: \.self) { scope in
                    TreePage(scope: scope, sits: sits, welcome: welcome, editingTiming: $editingTiming,
                             showStats: { statsScope = scope }, plan: planCard, begin: beginSit)
                    .tag(scope)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .background(Palette.background.ignoresSafeArea())
            // The dots sit down in the home indicator's strip rather than above it.
            .ignoresSafeArea(edges: .bottom)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                let scope = scope.wrappedValue
                ToolbarItem(placement: .topBarLeading) {
                    if let mode = scope.mode {
                        Button("\(mode.title) settings", systemImage: "wrench.adjustable") { practiceSettings = mode }
                            .accessibilityHint("Background sound and bells for this practice.")
                    } else {
                        Button("Settings", systemImage: "gearshape") { showingSettings = true }
                    }
                }
                if let lastSit {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Last sit", systemImage: "clock.arrow.circlepath") { editingSit = lastSit }
                            .accessibilityHint("Corrects the returns of your last sit, or deletes it.")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("How \(scope.mode?.title.lowercased() ?? "it") works", systemImage: "questionmark.circle") {
                        guide = GuideTopic(mode: scope.mode)
                    }
                }
            }
            .sheet(item: $guide) { GuideView(mode: $0.mode) }
            .sheet(isPresented: $showingSettings) {
                SettingsView {
                    session.forgetLastSit()
                    // A clean slate opens the way a first launch does.
                    showingIntro = true
                }
            }
            .sheet(item: $practiceSettings) { PracticeSettingsView(mode: $0) }
            .sheet(item: $editingSit) { LastSitView(sit: $0) }
            .fullScreenCover(item: $statsScope) { StatsView(mode: $0.mode) }
            .fullScreenCover(isPresented: .constant(session.isPresented)) {
                SessionView(session: session)
            }
            .shakeToUndoSit(session: session) { canOfferUndo }
            // The reminder leaves out a day already sat, so it follows the latest sit kept,
            // here or synced from another phone, and tops up its days whenever the app opens.
            .onChange(of: lastSit?.startedAt, initial: true) { _, start in
                Reminders.lastSitAt = start
                Reminders.reschedule()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Reminders.reschedule() }
            }
            .alert("Something went wrong", isPresented: .constant(session.errorMessage != nil)) {
                Button("OK") { session.errorMessage = nil }
            } message: {
                Text(session.errorMessage ?? "")
            }
        }
        // Over the whole screen rather than presented, so it opens beneath the launch ripple.
        .overlay {
            if showingIntro {
                IntroView(planUnderWay: false) { startsPlan in
                    if startsPlan { startPlan() }
                    introSeen = true
                    withAnimation { showingIntro = false }
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            // Only before a first sit: someone who has sat already knows their way.
            if !introSeen && sits.isEmpty { showingIntro = true } else { introSeen = true }
        }
    }

    /// The plan's card, on the tree of all practice while a plan is under way.
    private var planCard: PlanCard? {
        planToday.map { today in
            PlanCard(today: today, practices: practices, lastMode: lastSit?.mode,
                     begin: { beginSit(mode: $0, box: boxTiming, sigh: sighTiming, minutes: $1) },
                     close: { withAnimation { planStarted = 0 } })
        }
    }

    private func startPlan() {
        planStarted = Date.now.timeIntervalSince1970
        // The plan's card lives on the tree of all practice.
        page = TreeScope.all.storageKey
    }

    private func beginSit(mode: SessionMode, box: BoxTiming, sigh: SighTiming, minutes: Int) {
        let defaults = UserDefaults.standard
        let background = defaults.string(forKey: BackgroundSound.storageKey(mode))
            .flatMap(BackgroundSound.init(rawValue:)) ?? BackgroundSound()
        let begin = { [session, context, hapticsOnly, keepSitting, faceDownSilences, whys] (mood: Mood?) in
            // Their own reason to sit comes back now and then, as the sit settles in.
            let why = Why.forSit(entries: whys)
            session.begin(mode: mode, box: box, sigh: sigh, minutes: minutes, hapticsOnly: hapticsOnly,
                          keepSitting: keepSitting, faceDownSilences: faceDownSilences,
                          minuteBells: defaults.bool(forKey: SessionController.minuteBellKey(mode)),
                          minuteBell: MinuteBell.saved(mode, defaults: defaults),
                          speaksFocuses: SessionController.speaksFocuses(mode, defaults: defaults),
                          voiceVolume: SessionController.voiceVolume(mode, defaults: defaults),
                          background: background, moodBefore: mood, why: why, context: context)
            if why != nil, session.stage == .running { Why.shown() }
        }
        if ratesMood { session.checkIn(then: begin) } else { begin(nil) }
    }
}

/// A length split for the hour and minute dials.
private struct HoursMinutes {
    var hours: Int
    var minutes: Int

    init(_ total: Int) { (hours, minutes) = total.quotientAndRemainder(dividingBy: 60) }

    var total: Int { hours * 60 + minutes }
}

private struct GuideTopic: Identifiable {
    var mode: SessionMode?
    var id: String { mode?.rawValue ?? "all" }
}

/// One tree and its stats. A mode's page can also start a sit in that mode.
private struct TreePage: View {
    let scope: TreeScope
    let begin: (SessionMode, BoxTiming, SighTiming, Int) -> Void
    let showStats: () -> Void
    /// The greeting for someone coming back after a while, if they are.
    let welcome: String?
    /// Today's day of the starting plan, shown on the tree of all practice.
    let plan: PlanCard?
    private let sources: [RingSource]
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()
    @AppStorage private var lengthSlot: Int
    @AppStorage private var customMinutes: Int
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @Binding private var showingSettings: Bool
    /// The group whose rings stand out; the others fade back.
    @State private var selectedGroup: String?

    init(scope: TreeScope, sits: [Sit], welcome: String?, editingTiming: Binding<Bool>, showStats: @escaping () -> Void,
         plan: PlanCard?, begin: @escaping (SessionMode, BoxTiming, SighTiming, Int) -> Void) {
        self.scope = scope
        self.plan = plan
        self.showStats = showStats
        self.welcome = welcome
        _showingSettings = editingTiming
        self.begin = begin
        let grown = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
        // The global tree groups rings by mode; a mode's tree groups them by timing.
        sources = switch scope.mode {
        case nil: grown.map { $0.ringSource(group: $0.mode.rawValue) }
        case let mode?: grown.filter { $0.mode == mode }
            .map { $0.ringSource(group: mode.storedTiming($0.timing)) }
        }
        // Each mode remembers which length it picked, and its own custom length.
        // The first time, it starts from the length it kept before lengths could be set.
        let start = LengthChoice.migrating(
            minutes: UserDefaults.standard.object(forKey: "sessionMinutes.\(scope.storageKey)") as? Int)
        _lengthSlot = AppStorage(wrappedValue: start.slot, LengthChoice.storageKey(scope.storageKey))
        _customMinutes = AppStorage(wrappedValue: start.custom, LengthChoice.customKey(scope.storageKey))
    }

    private var rings: [TreeRing] {
        RingLayout.rings(for: sources, marksGaps: scope == .all)
    }

    private var groups: [RingStats] { RingStats.byGroup(sources) }

    /// Highlighting needs two groups to compare. A mode's timings show even alone,
    /// so you can see which timing the sits used.
    private var showsGroups: Bool {
        groups.count >= 2 || (scope.mode != nil && !groups.isEmpty)
    }

    /// The selection, unless its group is no longer on this tree.
    private var highlight: String? {
        selectedGroup.flatMap { group in groups.contains { $0.group == group } ? group : nil }
    }

    var body: some View {
        VStack(spacing: 24) {
            Label(scope.title, systemImage: scope.mode?.symbol ?? "tree")
                .font(.title3.weight(.medium))
                // Some symbols, like the wind's curl, rise above the label's frame, and the
                // paged view clips at its top edge.
                .padding(.top, 4)
            if let welcome {
                Text(welcome)
                    .font(.body.weight(.medium))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            TreeRingView(rings: rings, highlight: highlight, shape: .of(scope.mode))
                .contentShape(Circle())
                .onTapGesture(perform: showStats)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Shows the numbers behind this tree.")
                .padding(.horizontal, 24)
            if showsGroups {
                groupChips
            }
            Text(caption)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            controls
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        // Room for the page dots, which sit at the very bottom of the screen.
        .padding(.bottom, 36)
    }

    @ViewBuilder
    private var controls: some View {
        if let mode = scope.mode {
            VStack(spacing: 20) {
                settings(for: mode)
                lengthPicker
                Button {
                    begin(mode, boxTiming, sighTiming, choice.minutes(lengths: lengths, custom: customMinutes))
                } label: {
                    Text("Begin")
                        .font(.title3.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                // Extra room so a thumb picking a length doesn't land on Begin.
                .padding(.top, 20)
            }
        } else if let plan {
            plan
        } else {
            Text("Swipe to a practice to begin a sit.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(minHeight: 96)
        }
    }

    private var choice: LengthChoice { LengthChoice(slot: lengthSlot) }

    /// The four shared lengths, then this practice's own. Picking it shows hour and minute
    /// dials above the lengths, away from Begin, so turning them can't start a sit by accident.
    private var lengthPicker: some View {
        VStack(spacing: 12) {
            if choice == .custom {
                HStack(spacing: 0) {
                    dial("Hours", selection: customPart(\.hours), in: 0...SitLengths.maxHours, unit: "h")
                    dial("Minutes", selection: customPart(\.minutes), in: 0...59, unit: "min")
                }
                .frame(height: 120)
                .transition(.opacity)
            }
            Picker("Length", selection: $lengthSlot.animation()) {
                ForEach(0..<SitLengths.count, id: \.self) { slot in
                    Text(SitLengths.label(lengths[slot])).tag(slot)
                }
                Text("Custom").tag(SitLengths.count)
            }
            .pickerStyle(.segmented)
        }
    }

    private func dial(_ title: String, selection: Binding<Int>, in values: ClosedRange<Int>,
                      unit: String) -> some View {
        Picker(title, selection: selection) {
            ForEach(values, id: \.self) { Text("\($0) \(unit)").monospacedDigit().tag($0) }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity, maxHeight: 120)
        .clipped()
    }

    /// One dial's share of the custom length. A sit lasts at least a minute, so 0 h 0 min
    /// settles on 0 h 1 min.
    private func customPart(_ part: WritableKeyPath<HoursMinutes, Int>) -> Binding<Int> {
        Binding {
            HoursMinutes(SitLengths.clamped(customMinutes))[keyPath: part]
        } set: {
            var length = HoursMinutes(SitLengths.clamped(customMinutes))
            length[keyPath: part] = $0
            customMinutes = SitLengths.clamped(length.total)
        }
    }

    /// A mode's own settings, shown above the length. Modes without any show nothing.
    @ViewBuilder
    private func settings(for mode: SessionMode) -> some View {
        switch mode {
        case .box:
            Button {
                showingSettings = true
            } label: {
                Label("In \(boxTiming.inhale) · Hold \(boxTiming.holdIn) · Out \(boxTiming.exhale) · Hold \(boxTiming.holdOut) s",
                      systemImage: "slider.horizontal.3")
                    .monospacedDigit()
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Changes how long each step of the breath lasts.")
            .sheet(isPresented: $showingSettings) { BoxTimingView(timing: $boxTiming) }
        case .cyclicSigh:
            Button {
                showingSettings = true
            } label: {
                Label("In \(sighTiming.inhale) + \(SighTiming.topUp) · Out \(sighTiming.exhale) s",
                      systemImage: "slider.horizontal.3")
                    .monospacedDigit()
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Changes how long the inhale and the exhale last.")
            .sheet(isPresented: $showingSettings) { SighTimingView(timing: $sighTiming) }
        case .natural, .bodyScan, .lovingKindness, .openAwareness:
            EmptyView()
        }
    }

    /// One chip per group. Tapping one highlights its rings and shows its stats; tapping it again clears.
    private var groupChips: some View {
        let chips = HStack(spacing: 8) {
            ForEach(groups, id: \.group) { stats in
                if let group = stats.group {
                    GroupChip(label: label(for: group), swatch: swatch(for: group),
                              isSelected: highlight == group) {
                        selectedGroup = highlight == group ? nil : group
                    }
                }
            }
        }
        return ViewThatFits(in: .horizontal) {
            chips
            // Scrolls edge to edge rather than being cut off at the page margin.
            ScrollView(.horizontal) { chips }
                .scrollIndicators(.hidden)
                .contentMargins(.horizontal, 20, for: .scrollContent)
                .padding(.horizontal, -20)
        }
    }

    private func label(for group: String) -> String {
        switch scope.mode {
        case nil: SessionMode(rawValue: group)?.title ?? group
        case let mode?: mode.timingLabel(group) ?? group
        }
    }

    /// On the global tree each chip carries its mode's wood, which doubles as the legend.
    private func swatch(for group: String) -> Color? {
        scope.mode == nil ? SessionMode(rawValue: group).map { Wood.swatch(for: $0) } : nil
    }

    private var caption: String {
        let total = RingStats.total(of: sources)
        guard total.sits > 0 else {
            return scope.mode == nil ? "Your first ring will grow here." : "Your first \(scope.title.lowercased()) ring will grow here."
        }
        guard let highlight, let stats = groups.first(where: { $0.group == highlight }) else {
            return Self.describe(total)
        }
        return "\(label(for: highlight)) · \(Self.describe(stats))"
    }

    /// Counts on one line, the time they add up to on the next: "1,757 sits · 3,906 returns".
    private static func describe(_ stats: RingStats) -> String {
        "\(Format.count(stats.sits, "sit")) · \(Format.count(stats.returns, "return"))\n"
            + Format.practiceTime(minutes: stats.minutes)
    }
}

private struct GroupChip: View {
    let label: String
    let swatch: Color?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let swatch {
                    Circle()
                        .fill(swatch)
                        .overlay(Circle().strokeBorder(Wood.latewood, lineWidth: 1))
                        .frame(width: 12, height: 12)
                }
                Text(label)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? Color.accentColor.opacity(0.18) : Color(.secondarySystemFill)))
            .overlay(Capsule().strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Shows every ring again." : "Highlights these rings and shows their totals.")
    }
}

#Preview {
    HomeView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}
