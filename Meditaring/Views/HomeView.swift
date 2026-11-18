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

    var title: String { mode?.title ?? String(localized: "All practice", comment: "The tree of every practice together, as a title or a choice") }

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
    @Environment(\.colorScheme) private var colorScheme
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @Query(sort: \WhyEntry.writtenAt) private var whys: [WhyEntry]
    @State private var session = SessionController()
    @State private var guide: GuideTopic?
    @State private var showingSettings = false
    @State private var editingSit: Sit?
    /// The practice whose own settings are open, if any.
    @State private var practiceSettings: SessionMode?
    /// The tree whose stats are open, if any.
    @State private var statsScope: TreeScope?
    /// The tree being explored up close, if any.
    @State private var exploreScope: TreeScope?
    /// Whether the key to the wood is open.
    @State private var showingKey = false
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    @AppStorage(SessionController.keepSittingKey) private var keepSitting = false
    @AppStorage(SessionController.faceDownSilencesKey) private var faceDownSilences = true
    @AppStorage(Mood.ratingsKey) private var ratesMood = Mood.ratingsDefault
    @AppStorage(SitTextBrightness.showHintKey) private var showsTapHint = true
    @AppStorage(SitTextBrightness.hintRetiredKey) private var tapHintRetired = false
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    @AppStorage(StartingPlan.startedKey) private var planStarted = 0.0
    @AppStorage(StartingPlan.introSeenKey) private var introSeen = false
    /// The introduction, which opens on its own before a first sit.
    @State private var showingIntro = false
    /// Set while the introduction's first sit covers it: it steps aside, then comes back on its pages.
    @State private var introAway = false
    /// The app opens on the page last used, the default mode the first time.
    @AppStorage("homePage") private var page = SessionMode.default.rawValue
    /// Every tree, laid out once per change to the sits rather than on every redraw.
    @State private var forest: [TreeScope: TreeData] = [:]
    /// Where each page's tree sits on screen, so a sit's summary can carry its tree back to it.
    /// Kept out of observation: it changes with every frame of a swipe.
    @State private var treeFrames = TreeFrames()
    /// When the trees were last looked at, so a new day can show the rings that went into the heartwood since.
    @AppStorage("treeSeenAt") private var treeSeenAt = 0.0
    /// The last look before today's, while the page on screen has yet to show its merge.
    @State private var mergeSince: Date?
    /// Set while the ring/silent switch is being checked, just before a sit begins.
    @State private var checkingSilentSwitch = false
    /// A sit waiting to begin while the phone is on silent, until haptics only is taken or refused.
    @State private var silentSwitchOffer: SilentSwitchOffer?
    /// How far the light on the trees has gone down: it sets as a sit begins, before the night closes in.
    @State private var sunset = 0.0
    /// The gestures of the trees already told of, or found, and when one was last told.
    @AppStorage(TreeHint.seenKey) private var hintsSeen = ""
    @AppStorage(TreeHint.shownAtKey) private var hintShownAt = 0.0
    /// The last year of sitting told as it came round.
    @AppStorage(YearOfRings.celebratedKey) private var yearsCelebrated = 0
    @AppStorage(SeasonalIcon.key) private var iconFollowsSeasons = false
    /// A year being told, with its tree as it stood on the anniversary.
    @State private var yearShown: YearShown?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        !session.isPresented && guide == nil && !showingSettings && editingSit == nil
            && statsScope == nil && exploreScope == nil && practiceSettings == nil && !showingIntro && yearShown == nil
            && !showingKey
    }

    /// What the trees can do that nothing on screen says, told once each as the sits build up,
    /// and only with nothing open over the trees.
    private var hint: TreeHint? {
        _ = scenePhase
        guard canOfferUndo else { return nil }
        // A replay is a motion, so with Reduce Motion there's none to tell of.
        let seen = TreeHint.decode(hintsSeen).union(reduceMotion ? [.replay] : [])
        return TreeHint.next(sitsKept: sits.count(where: { $0.sitSeconds >= Sit.minimumSeconds }),
                             seen: seen,
                             lastShown: hintShownAt > 0 ? Date(timeIntervalSince1970: hintShownAt) : nil)
    }

    /// A hint told, or its gesture found, so it's never told again.
    private func hintDone(_ hint: TreeHint, told: Bool) {
        var seen = TreeHint.decode(hintsSeen)
        guard told || !seen.contains(hint) else { return }
        seen.insert(hint)
        hintsSeen = TreeHint.encode(seen)
        if told { hintShownAt = Date.now.timeIntervalSince1970 }
    }

    /// One page of trees, the hint and the merge only on the page on screen.
    private func treePage(_ scope: TreeScope, at index: Int, of pages: [TreeScope]) -> TreePage {
        let onScreen = scope == self.scope.wrappedValue
        let neighbours = (left: index > 0 ? TrunkShape.of(pages[index - 1].mode) : nil,
                          right: index + 1 < pages.count ? TrunkShape.of(pages[index + 1].mode) : nil)
        return TreePage(scope: scope, data: tree(scope), welcome: welcome,
                        openSettings: { practiceSettings = $0 },
                        quickStart: quickStart, goTo: { page = TreeScope.mode($0).storageKey },
                        mergeSince: onScreen ? mergeSince : nil,
                        mergeShown: { mergeSince = nil },
                        hint: onScreen ? hint : nil,
                        hintDone: { hintDone($0, told: $1) },
                        neighbours: neighbours,
                        frames: treeFrames,
                        showStats: { statsScope = scope }, explore: { exploreScope = scope },
                        plan: planCard, begin: { beginSit(mode: $0, box: $1, sigh: $2, minutes: $3) })
    }

    private func tree(_ scope: TreeScope) -> TreeData {
        forest[scope] ?? TreeData(scope: scope, sits: sits)
    }

    /// Lays every tree out again, practices that are off included, so turning one on is instant.
    private func growForest() {
        let scopes = [TreeScope.all] + SessionMode.allCases.map(TreeScope.mode)
        forest = Dictionary(uniqueKeysWithValues: scopes.map { ($0, TreeData(scope: $0, sits: sits)) })
        TreeSnapshot.save(tree: forest[.all], lastSitAt: lastSit?.startedAt)
    }

    #if DEBUG
    /// MEDITARING_DEBUG_TREE's `open=…`: a sheet over the page on screen, for checking its layout.
    private func debugOpen(_ name: String) {
        let mode = scope.wrappedValue.mode
        switch name {
        case "settings": showingSettings = true
        case "guide": guide = GuideTopic(mode: mode)
        case "practice": practiceSettings = mode ?? .default
        case "sit": editingSit = lastSit
        case "key": showingKey = true
        case "stats": statsScope = scope.wrappedValue
        case "intro": showingIntro = true
        default: break
        }
    }
    #endif

    var body: some View {
        let pages = TreeScope.pages(for: practices)
        NavigationStack {
            TabView(selection: scope) {
                ForEach(Array(pages.enumerated()), id: \.element) { index, scope in
                    treePage(scope, at: index, of: pages)
                    .tag(scope)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background(Palette.background.ignoresSafeArea())
            // The dots sit down in the home indicator's strip rather than above it.
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottom) {
                // Down in the home indicator's strip, where the system's dots would be.
                TrunkDots(pages: pages, selection: scope)
                    .padding(.bottom, 14)
                    .ignoresSafeArea(edges: .bottom)
            }
            .navigationBarTitleDisplayMode(.inline)
            // Two places only: Settings at the leading edge, whichever tree is on screen, and the
            // tree's own menu at the trailing edge. A practice's settings open from the line above
            // its lengths, which says what they're set to.
            .toolbar {
                let scope = scope.wrappedValue
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { showingSettings = true }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    treeMenu(scope)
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
            .sheet(isPresented: $showingKey) { TreeKeyView() }
            .fullScreenCover(item: $yearShown) { shown in
                YearRingView(year: shown.year, tree: shown.tree) { yearShown = nil }
            }
            .fullScreenCover(item: $statsScope) { StatsView(mode: $0.mode) }
            .fullScreenCover(item: $exploreScope) { scope in
                ExploreView(scope: scope, data: tree(scope), sits: sits)
            }
            .shakeToUndoSit(session: session) { canOfferUndo }
            // The reminder leaves out a day already sat, so it follows the latest sit kept,
            // here or synced from another phone, and tops up its days whenever the app opens.
            // Each rescheduling rewrites every pending reminder, so a change of language (which
            // restarts the app) puts them in the new language from that first launch.
            .onChange(of: lastSit?.startedAt, initial: true) { _, start in
                Reminders.lastSitAt = start
                Reminders.reschedule()
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Reminders.reschedule()
                beginRequestedSit()
                offerYear()
                SeasonalIcon.apply(following: iconFollowsSeasons)
                // The sapwood follows the calendar, so a new day may merge rings into the heartwood.
                growForest()
                noteTreesSeen()
            }
            .onChange(of: sits.map(SitPrint.init), initial: true) {
                // A running sit saves itself every few seconds; its tree grows once, as it ends.
                if !session.isSitting {
                    growForest()
                    retireTapHint()
                }
            }
            .onChange(of: session.isSitting) { _, sitting in
                if !sitting { growForest() }
            }
            // On the main queue whatever thread asked: an intent may run anywhere.
            .onReceive(NotificationCenter.default.publisher(for: PendingSit.requested).receive(on: DispatchQueue.main)) { _ in
                beginRequestedSit()
            }
            #if DEBUG
            .task { await DebugTree.run(page: { page = $0 }, open: debugOpen) }
            #endif
            .alert("Your iPhone is on silent", isPresented: Binding { silentSwitchOffer != nil } set: {
                if !$0 { silentSwitchOffer = nil }
            }, presenting: silentSwitchOffer) { offer in
                Button("Haptics Only") { offer.start(true) }
                Button("Play Sound") { offer.start(false) }
            } message: { _ in
                Text("Sit with haptics only? The phone taps the breath, each return, and the end of the sit; keep it unlocked. Or play the sound as usual: it plays even on silent.")
            }
            .alert("Something went wrong", isPresented: .constant(session.errorMessage != nil)) {
                Button("OK") { session.errorMessage = nil }
            } message: {
                Text(session.errorMessage ?? "")
            }
        }
        // Hidden from VoiceOver while a sit covers it, and its light stops following the phone.
        .accessibilityHidden(session.isPresented)
        .environment(\.woodLightFollowsTilt, !session.isPresented)
        .environment(\.woodSunset, sunset)
        // The sun sets over the slice as a sit begins, and the night closes in after it. Once the
        // summary covers the trees, the light is back where the day has it, for the tree to come home to.
        .onChange(of: session.isPresented) { _, presented in
            if showingIntro {
                // Over the sit's night as it falls, the welcome's own night fades away beneath it;
                // once the tree has come home, the introduction comes back on its pages.
                withAnimation(presented ? .easeInOut(duration: 1).delay(0.9) : .easeInOut(duration: 0.8).delay(0.8)) {
                    introAway = presented
                }
            }
            if presented && !reduceMotion {
                withAnimation(SessionView.sunset) { sunset = 1 }
            } else {
                sunset = 0
            }
        }
        .onChange(of: session.isFinished) { _, finished in
            if finished { sunset = 0 }
        }
        // Over the whole screen rather than presented, so the night can fade in over the tree and
        // the summary can hand its tree back to the one beneath it.
        .overlay {
            let scope = scope.wrappedValue
            SessionLayer(session: session, tree: tree(scope), shape: .of(scope.mode)) { treeFrames[scope] }
        }
        // Over the whole screen rather than presented, so it opens beneath the launch ripple.
        .overlay {
            if showingIntro {
                IntroView(planUnderWay: false, beginFirstSit: beginFirstSit, hidden: introAway, hasRing: lastSit != nil) { startsPlan in
                    if startsPlan { startPlan() }
                    introSeen = true
                    withAnimation { showingIntro = false }
                }
                .opacity(introAway ? 0 : 1)
                .allowsHitTesting(!introAway)
                .accessibilityHidden(introAway)
                .transition(.opacity)
            }
        }
        .onAppear {
            // Only before a first sit: someone who has sat already knows their way.
            if !introSeen && sits.isEmpty { showingIntro = true } else { introSeen = true }
            beginRequestedSit()
            #if DEBUG
            // MEDITARING_DEBUG_MERGE_DAYS=3 pretends the trees were last seen that many days ago.
            if let days = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_MERGE_DAYS"].flatMap(Double.init) {
                treeSeenAt = Date.now.timeIntervalSince1970 - days * 86_400
            }
            #endif
            noteTreesSeen()
            offerYear()
        }
    }

    /// Everything a tree can do beyond being looked at: up close, the last sit, sharing, and how
    /// it works. Its label is the tree's own mark, so the menu reads as "this tree".
    private func treeMenu(_ scope: TreeScope) -> some View {
        let hasSits = tree(scope).total.sits > 0
        return Menu {
            if hasSits {
                Button("Explore this tree", systemImage: "plus.magnifyingglass") {
                    exploreScope = scope
                    hintDone(.explore, told: false)
                }
            }
            if let lastSit {
                Button("Last sit", systemImage: "clock.arrow.circlepath") { editingSit = lastSit }
            }
            if hasSits {
                Section {
                    ShareLink(item: TreePosterFile(title: scope.title, data: tree(scope), shape: .of(scope.mode)),
                              preview: SharePreview("\(scope.title), as a print", image: PracticeMark.image(scope.mode, side: 60))) {
                        Label("Share as a print", systemImage: "photo.artframe")
                    }
                    ShareLink(item: TreeWallpaperFile(title: scope.title, data: tree(scope), shape: .of(scope.mode),
                                                      dark: colorScheme == .dark),
                              preview: SharePreview("\(scope.title), as a wallpaper", image: Image(systemName: "lock.iphone"))) {
                        Label("Save as a wallpaper", systemImage: "lock.iphone")
                    }
                }
            }
            Section {
                Button("Reading the wood", systemImage: "book.closed") { showingKey = true }
                Button(scope.mode.map { String(localized: "How \($0.titleInSentence) works", comment: "Home, the tree's menu: opens the practice's guide; the practice as named mid-sentence, 'How body scan works'") }
                       ?? String(localized: "How it works", comment: "Guide: its title on the tree of all practice, and the tree menu's button that opens it there"), systemImage: "questionmark.circle") {
                    guide = GuideTopic(mode: scope.mode)
                }
            }
        } label: {
            PracticeMark(mode: scope.mode)
                .frame(width: 22, height: 22)
                .accessibilityLabel("This tree")
        }
        .accessibilityLabel("This tree")
        .accessibilityHint("Explore it up close, open the last sit, share it, read the key to its wood, or see how it works.")
    }

    /// What the tree of all practice offers to begin when no plan is under way: the practice sat
    /// last, if it's still on, at the length its own page has chosen.
    private var quickStart: QuickStart {
        let mode = lastSit.flatMap { practices.isEnabled($0.mode) ? $0.mode : nil }
            ?? (practices.isEnabled(.default) ? .default : practices.enabled.first ?? .default)
        return QuickStart(mode: mode, minutes: Self.savedMinutes(for: mode))
    }

    /// A practice's chosen length as its page keeps it; nil for an open sit.
    private static func savedMinutes(for mode: SessionMode, defaults: UserDefaults = .standard) -> Int? {
        let key = TreeScope.mode(mode).storageKey
        let start = LengthChoice.migrating(minutes: defaults.object(forKey: "sessionMinutes.\(key)") as? Int)
        let choice = LengthChoice(slot: defaults.object(forKey: LengthChoice.storageKey(key)) as? Int ?? start.slot)
            .available(for: mode)
        let lengths = defaults.string(forKey: SitLengths.storageKey).flatMap(SitLengths.init(rawValue:)) ?? SitLengths()
        let custom = defaults.object(forKey: LengthChoice.customKey(key)) as? Int ?? start.custom
        return choice.minutes(lengths: lengths, custom: custom)
    }

    /// On the first look after an anniversary of the first sit, that year is told: once, and
    /// only within a month of it, with nothing else open and no sit under way.
    private func offerYear() {
        guard yearShown == nil else { return }
        let kept = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
        let records = kept.map(\.record)
        var number = YearOfRings.due(firstSit: records.first?.date, celebrated: yearsCelebrated)
        #if DEBUG
        // MEDITARING_DEBUG_YEAR=1 tells that year at launch, whatever the calendar says.
        if let forced = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_YEAR"].flatMap(Int.init) { number = forced }
        #endif
        guard let number, let year = YearOfRings(number: number, records: records) else { return }
        let tree = TreeData(scope: .all, sits: kept.filter { $0.startedAt < year.end }, now: year.end)
        Task {
            // After the opening ripple, onto a quiet home screen.
            try? await Task.sleep(for: .seconds(1.8))
            guard canOfferUndo, !session.isPresented, yearShown == nil else { return }
            yearsCelebrated = max(yearsCelebrated, number)
            yearShown = YearShown(year: year, tree: tree)
        }
    }

    /// On the day's first look at the trees, the page on screen shows the rings that went into
    /// the heartwood since the last look.
    private func noteTreesSeen() {
        let now = Date.now
        defer { treeSeenAt = now.timeIntervalSince1970 }
        guard treeSeenAt > 0, !session.isPresented, !showingIntro else { return }
        let seen = Date(timeIntervalSince1970: treeSeenAt)
        if !Calendar.current.isDate(seen, inSameDayAs: now) { mergeSince = seen }
    }

    /// The plan's card, on the tree of all practice while a plan is under way.
    private var planCard: PlanCard? {
        planToday.map { today in
            PlanCard(today: today, practices: practices, lastMode: lastSit?.mode,
                     begin: { beginSit(mode: $0, box: boxTiming, sigh: sighTiming, minutes: $1) },
                     close: { withAnimation { planStarted = 0 } })
        }
    }

    /// Begins a sit asked for from Siri, Shortcuts, the Action button or Control Center: the
    /// practice it named, else the one on screen, else the one sat last, at that practice's length.
    private func beginRequestedSit() {
        guard !session.isPresented, !showingIntro, let request = PendingSit.take() else { return }
        let mode = request.practice.flatMap(SessionMode.init(rawValue:)) ?? scope.wrappedValue.mode
            ?? lastSit?.mode ?? .default
        let key = TreeScope.mode(mode).storageKey
        let minutes = request.minutes.map(SitLengths.clamped) ?? Self.savedMinutes(for: mode)
        // Nothing stays open over the sit, and its summary returns to that practice's tree.
        guide = nil
        showingSettings = false
        editingSit = nil
        statsScope = nil
        exploreScope = nil
        practiceSettings = nil
        showingKey = false
        if practices.isEnabled(mode) { page = key }
        beginSit(mode: mode, box: boxTiming, sigh: sighTiming, minutes: minutes)
    }

    /// The sit screen's tap hint goes once the gestures are known, a single time: turned back on, it stays.
    private func retireTapHint() {
        let kept = sits.count(where: { $0.sitSeconds >= Sit.minimumSeconds })
        guard SitTextBrightness.retiresHint(sitsKept: kept, retired: tapHintRetired) else { return }
        tapHintRetired = true
        showsTapHint = false
    }

    /// The introduction's first sit: a minute of the natural breath, on the tree of all practice,
    /// so its ring is the first there. Its voice reminder is left out: the welcome promised a quiet
    /// minute with nothing more to follow, and a voice midway would be a new instruction.
    private func beginFirstSit() {
        page = TreeScope.all.storageKey
        beginSit(mode: IntroView.firstSitMode, box: boxTiming, sigh: sighTiming, minutes: IntroView.firstSitMinutes,
                 asksMood: false, remindsToAllow: false, countsBreaths: false)
    }

    private func startPlan() {
        planStarted = Date.now.timeIntervalSince1970
        // The plan's card lives on the tree of all practice.
        page = TreeScope.all.storageKey
    }

    /// Nil `minutes` begins an open-ended sit. `asksMood` false leaves out the rating either side,
    /// for the introduction's first minute, which is only slide and sit. `remindsToAllow` false
    /// leaves out the practice's voice reminder whatever its setting, and `countsBreaths` false its count.
    private func beginSit(mode: SessionMode, box: BoxTiming, sigh: SighTiming, minutes: Int?, asksMood: Bool = true,
                          remindsToAllow: Bool = true, countsBreaths: Bool = true) {
        guard !session.isPresented, !checkingSilentSwitch else { return }
        let defaults = UserDefaults.standard
        let background = defaults.string(forKey: BackgroundSound.storageKey(mode))
            .flatMap(BackgroundSound.init(rawValue:)) ?? BackgroundSound()
        let start = { [session, context, keepSitting, faceDownSilences, whys, ratesMood] (hapticsOnly: Bool) in
            let begin = { (mood: Mood?) in
                // Their own reason to sit comes back now and then, as the sit settles in.
                let why = Why.forSit(entries: whys)
                session.begin(mode: mode, box: box, sigh: sigh, minutes: minutes, hapticsOnly: hapticsOnly,
                              soundOnly: defaults.bool(forKey: SitCues.soundOnlyKey),
                              keepSitting: keepSitting, faceDownSilences: faceDownSilences,
                              minuteBells: defaults.bool(forKey: SessionController.minuteBellKey(mode)),
                              minuteBell: MinuteBell.saved(mode, defaults: defaults),
                              returnSound: ReturnSound.saved(defaults: defaults),
                              speaksFocuses: SessionController.speaksFocuses(mode, defaults: defaults),
                              focusCue: FocusCue.saved(mode, defaults: defaults),
                              focusParts: FocusParts.saved(defaults: defaults),
                              remindsToAllow: remindsToAllow && SessionController.remindsToAllow(mode, defaults: defaults),
                              voiceVolume: SessionController.voiceVolume(mode, defaults: defaults),
                              breathSound: BreathSound.saved(mode, defaults: defaults),
                              breathVolume: BreathSound.volume(mode, defaults: defaults),
                              breathTones: BreathTones.saved(defaults: defaults),
                              counting: countsBreaths ? BreathCounting.saved(defaults: defaults) : BreathCounting(),
                              background: background,
                              spatial: SpatialSound.isOn(defaults: defaults),
                              followsHead: SpatialSound.followsHead(defaults: defaults),
                              moodBefore: mood, why: why, context: context)
                if why != nil, session.stage == .running { Why.shown() }
            }
            if ratesMood && asksMood { session.checkIn(then: begin) } else { begin(nil) }
        }
        // On silent, the sit would still play aloud: it offers to keep to haptics this once.
        guard !hapticsOnly else { return start(true) }
        checkingSilentSwitch = true
        Task {
            let silent = await SilentSwitch.isOn()
            checkingSilentSwitch = false
            if silent { silentSwitchOffer = SilentSwitchOffer(start: start) } else { start(false) }
        }
    }
}

/// A length split for the hour and minute dials.
private struct HoursMinutes {
    var hours: Int
    var minutes: Int

    init(_ total: Int) { (hours, minutes) = total.quotientAndRemainder(dividingBy: 60) }

    var total: Int { hours * 60 + minutes }
}

/// A year of sitting to tell, with the tree as it stood when the year came round.
private struct YearShown: Identifiable {
    let year: YearOfRings
    let tree: TreeData
    var id: Int { year.number }
}

/// A sit held back while the phone is on silent: `start(true)` begins it with haptics only.
private struct SilentSwitchOffer {
    let start: (Bool) -> Void
}

/// The sit the tree of all practice offers when no plan is under way. Nil minutes is an open sit.
struct QuickStart: Equatable {
    let mode: SessionMode
    let minutes: Int?
}

private struct GuideTopic: Identifiable {
    var mode: SessionMode?
    var id: String { mode?.rawValue ?? "all" }
}

/// Where each page's tree is on screen. A plain reference, so writing to it never redraws the home screen.
final class TreeFrames {
    private var frames: [TreeScope: CGRect] = [:]

    subscript(scope: TreeScope) -> CGRect? {
        get { frames[scope] }
        set { frames[scope] = newValue }
    }
}

/// One tree and its stats. A mode's page can also start a sit in that mode.
///
/// The tree breathes, barely; a tap on a ring says what it holds; holding the tree replays its
/// growth from the pith; and as the page is swiped its outline melts into the next practice's.
private struct TreePage: View {
    let scope: TreeScope
    let data: TreeData
    let begin: (SessionMode, BoxTiming, SighTiming, Int?) -> Void
    let showStats: () -> Void
    let explore: () -> Void
    /// The greeting for someone coming back after a while, if they are.
    let welcome: String?
    /// Today's day of the starting plan, shown on the tree of all practice.
    let plan: PlanCard?
    /// The trunk shapes of the pages either side, which this tree's outline melts into as it's swiped.
    let neighbours: (left: TrunkShape?, right: TrunkShape?)
    let frames: TreeFrames
    /// The last look at the trees before today's, when this page is to show what merged since.
    let mergeSince: Date?
    let mergeShown: () -> Void
    /// A gesture of the tree to tell of, once, in the line under it.
    let hint: TreeHint?
    /// Called as a hint is told (true), or as its gesture is found without it (false).
    let hintDone: (TreeHint, Bool) -> Void
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()
    @AppStorage private var lengthSlot: Int
    @AppStorage private var customMinutes: Int
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    /// Opens a practice's own settings, from the line that says what its sit will be.
    let openSettings: (SessionMode) -> Void
    /// What the tree of all practice offers to begin when no plan is under way.
    let quickStart: QuickStart
    /// Turns to a practice's page.
    let goTo: (SessionMode) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.woodSunset) private var sunset
    /// The group whose rings stand out; the others fade back.
    @State private var selectedGroup: String?
    /// The group that stood out before, while the change fades through.
    @State private var fadingGroup: String?
    /// How wide the row of group chips is, so they can sit centred while they fit.
    @State private var chipRowWidth = 0.0
    /// How far above and below the chips their row still catches a sideways swipe.
    private static let chipCatch = 10.0
    @State private var highlightClock = 0.0
    @State private var replayClock = 0.0
    /// The ring tapped to see what it holds, or every ring of the day tapped.
    @State private var selectedRing: ClosedRange<Int>?
    /// How far round the tree it was tapped, for the label that says what it holds.
    @State private var selectedFraction = 0.6
    @State private var treeSize = CGSize.zero
    /// How far the page is swiped off centre, as a fraction of its width: negative to the left.
    @State private var slide = 0.0
    /// A short page, as on iPhone Duo's outer display or a small iPhone: the rows close up so the
    /// title, the tree's line and the controls all keep their room.
    @State private var compact = false
    /// The width of the tree of all practice's line naming the practice and length, kept to one
    /// line, and the width it has: it goes onto two lines when it would not fit.
    @State private var quickLineWidth = 0.0
    @State private var quickRoom = 0.0
    /// Rings going into the heartwood, and when they began to.
    @State private var merge: (plan: HeartwoodMerge, start: Date)?
    /// Names a month that has just settled into the heartwood, for a few seconds.
    @State private var settledLine: String?
    /// A hint being told, in place of the totals, for a few seconds.
    @State private var hintLine: TreeHint?

    static let mergeSeconds = 2.6
    /// The least height the tree keeps at the largest text sizes.
    static let smallestTree = 120.0
    /// The same on a short page, such as the iPhone Duo's outer display, where the plan's card and
    /// a longer translated line need the room.
    static let smallestCompactTree = 72.0
    /// Below this page height the rows close up (`compact`). An iPhone 18 Pro's page is about 760.
    nonisolated static let compactHeight = 680.0

    init(scope: TreeScope, data: TreeData, welcome: String?, openSettings: @escaping (SessionMode) -> Void,
         quickStart: QuickStart, goTo: @escaping (SessionMode) -> Void,
         mergeSince: Date?, mergeShown: @escaping () -> Void,
         hint: TreeHint? = nil, hintDone: @escaping (TreeHint, Bool) -> Void = { _, _ in },
         neighbours: (left: TrunkShape?, right: TrunkShape?), frames: TreeFrames, showStats: @escaping () -> Void,
         explore: @escaping () -> Void, plan: PlanCard?, begin: @escaping (SessionMode, BoxTiming, SighTiming, Int?) -> Void) {
        self.scope = scope
        self.data = data
        self.plan = plan
        self.mergeSince = mergeSince
        self.mergeShown = mergeShown
        self.hint = hint
        self.hintDone = hintDone
        self.neighbours = neighbours
        self.frames = frames
        self.showStats = showStats
        self.explore = explore
        self.welcome = welcome
        self.openSettings = openSettings
        self.quickStart = quickStart
        self.goTo = goTo
        self.begin = begin
        // Each mode remembers which length it picked, and its own custom length.
        // The first time, it starts from the length it kept before lengths could be set.
        let start = LengthChoice.migrating(
            minutes: UserDefaults.standard.object(forKey: "sessionMinutes.\(scope.storageKey)") as? Int)
        _lengthSlot = AppStorage(wrappedValue: start.slot, LengthChoice.storageKey(scope.storageKey))
        _customMinutes = AppStorage(wrappedValue: start.custom, LengthChoice.customKey(scope.storageKey))
    }

    private var groups: [RingStats] { data.groups }

    /// Highlighting needs two groups to compare. A mode's timings show even alone,
    /// so you can see which timing the sits used.
    private var showsGroups: Bool {
        groups.count >= 2 || (scope.mode != nil && !groups.isEmpty)
    }

    /// The selection, unless its group is no longer on this tree.
    private var highlight: String? {
        selectedGroup.flatMap { group in groups.contains { $0.group == group } ? group : nil }
    }

    /// This practice's outline, partway into a neighbour's while the page is swiped.
    private var shape: TrunkShape {
        let own = TrunkShape.of(scope.mode)
        if slide > 0, let left = neighbours.left { return .blend(own, left, by: slide) }
        if slide < 0, let right = neighbours.right { return .blend(own, right, by: -slide) }
        return own
    }

    /// What the selection holds, while it's still on the tree.
    private var selectionText: String? {
        selectedRing.flatMap { data.rings.indices.contains($0.upperBound) ? RingSelection.describe($0, in: data.rings) : nil }
    }

    private var selectedPoint: CGPoint {
        selectedRing.flatMap {
            TreeRingView.point(onPick: $0, fraction: selectedFraction, in: treeSize, rings: data.rings, shape: shape,
                               reserve: waiting)
        } ?? .zero
    }

    var body: some View {
        VStack(spacing: compact ? 12 : 24) {
            Label(practice: scope.mode, title: scope.title)
                .font(.serif(.title3, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
                // Some symbols, like the wind's curl, rise above the label's frame, and the
                // paged view clips at its top edge.
                .padding(.top, 4)
            Spacer(minLength: 0)
            // The tree gives up its room first as the text grows, down to a size still worth looking at.
            tree
                .padding(.horizontal, 24)
                .frame(minHeight: compact ? Self.smallestCompactTree : Self.smallestTree)
            if showsGroups {
                groupChips
            }
            Button(action: showStats) {
                // Set like the label beside a specimen: serif, old-style figures, a little open.
                // The tree's one voice: whatever is said here is said alone (see `TreeLine`).
                Text(line.text)
                    .oldStyleFont(.callout)
                    .tracking(0.3)
                    .lineSpacing(2)
                    .foregroundStyle(line.isGreeting ? .primary : .secondary)
                    .multilineTextAlignment(.center)
                    // Three lines at most: a hint or a welcome wraps, and the tree keeps its room.
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                    .animation(Motion.change, value: line)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows the numbers behind this tree.")
            .layoutPriority(1)
            Spacer(minLength: 0)
            controls
                .layoutPriority(1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        // Room for the page dots, which sit at the very bottom of the screen, with air between them and Begin.
        .padding(.bottom, compact ? 46 : 54)
        // The page fills the height it's offered whatever the spacing, so this can't feed back on itself.
        .onGeometryChange(for: Bool.self) { $0.size.height < Self.compactHeight } action: { compact = $0 }
        // Behind everything, so it only catches taps that land on bare page: off the tree, a tap
        // lets go of the day picked on it. Buttons, chips and the tree itself keep their own taps.
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { selectedRing = nil }
                .accessibilityHidden(true)
        }
        .onGeometryChange(for: Double.self) { proxy in
            let frame = proxy.frame(in: .global)
            return frame.width > 0 ? frame.minX / frame.width : 0
        } action: { slide = reduceMotion ? 0 : min(max($0, -1), 1) }
        .onChange(of: data.rings.count) { selectedRing = nil }
        .onChange(of: mergeSince, initial: true) { _, since in
            guard let since else { return }
            mergeShown()
            showMerge(since: since)
        }
        .task(id: hint) {
            guard let hint else { return }
            try? await Task.sleep(for: .seconds(TreeHint.delaySeconds))
            guard !Task.isCancelled, abs(slide) < 0.02, settledLine == nil, merge == nil,
                  TreeLine.hasRoom(highlight: highlight, welcome: welcome) else { return }
            withAnimation(Motion.speak) { hintLine = hint }
            // Told, so it isn't told again; that ends this task, so the line goes on its own.
            hintDone(hint, true)
            Task {
                try? await Task.sleep(for: .seconds(TreeHint.showsForSeconds))
                withAnimation(Motion.speak) { hintLine = nil }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedRing)
        .sensoryFeedback(.selection, trigger: lengthSlot)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: replayClock)
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: DebugTree.step)) { note in
            guard abs(slide) < 0.5, let step = note.object as? DebugTree.Step else { return }
            switch step {
            case .select(let fromOutside):
                selectedRing = RingSelection.pick(holding: data.rings.count - 1 - fromOutside, in: data.rings, byDay: true)
                selectedFraction = 0.6
            case .replay: replay()
            case .highlight(let group): highlight(group)
            case .explore: explore()
            case .page, .zoom, .loupe: break
            }
        }
        #endif
    }

    private var tree: some View {
        TimelineView(.animation(paused: merge == nil)) { timeline in
            treeRings(merge.map { $0.plan.rings(at: timeline.date.timeIntervalSince($0.start) / Self.mergeSeconds) } ?? data.rings)
        }
    }

    /// The rings that went into the heartwood since the last look slide in and darken, once the
    /// opening has settled; a month whose last sits went in is named for a moment.
    private func showMerge(since: Date) {
        guard !reduceMotion, let plan = HeartwoodMerge(sources: data.sources, marksGaps: scope == .all, before: since)
        else { return }
        Task {
            merge = (plan, .distantFuture)
            // After the opening ripple, and a moment to see the tree as it was.
            try? await Task.sleep(for: .seconds(3))
            merge = (plan, .now)
            // Under a welcome the month still settles, only without its line.
            if welcome == nil {
                withAnimation(Motion.speak) { settledLine = plan.settledLine() }
            }
            try? await Task.sleep(for: .seconds(Self.mergeSeconds))
            merge = nil
            try? await Task.sleep(for: .seconds(4))
            withAnimation(Motion.speak) { settledLine = nil }
        }
    }

    private func treeRings(_ rings: [TreeRing]) -> some View {
        TreeRingView(rings: rings, highlight: highlight, fadingHighlight: fadingGroup,
                     highlightClock: highlightClock, replayClock: replayClock, selected: selectedRing, shape: shape,
                     lifelike: true, waiting: waiting)
            .animation(Motion.change, value: waiting)
            .overlay { WoodSheen(rings: data.rings, shape: shape, sunset: sunset, reserve: waiting) }
            .background { LampPool().opacity(1 - sunset) }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                treeSize = frame.size
                // Only at rest, where a summary would carry its tree back to.
                if abs(slide) < 0.001 { frames[scope] = frame }
            }
            .modifier(Breathing(active: !reduceMotion,
                                steps: TreeBreath.steps(mode: scope.mode, sigh: sighTiming, box: boxTiming)))
            .contentShape(Circle())
            .onTapGesture { location in select(at: location) }
            .onLongPressGesture(minimumDuration: 0.45) { replay() }
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(selectionText ?? "")
            .accessibilityHint("Swipe up or down to go through it a day at a time. Double-tap for the numbers behind it.")
            .accessibilityAction { showStats() }
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }
            .accessibilityAction(named: "Explore this tree") { explore() }
            .accessibilityAction(named: "Replay its growth") { replay() }
            // Over the tree's gestures, so its arrows take their own taps. VoiceOver reads the same
            // text as the tree's value and steps by swiping, so it skips the label.
            .overlay {
                if let selectionText, abs(slide) < 0.02 {
                    RingCallout(text: selectionText, point: selectedPoint, area: treeSize,
                                older: canStep(-1) ? { step(-1) } : nil, newer: canStep(1) ? { step(1) } : nil)
                        .id(selectedRing)
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        .accessibilityHidden(true)
                }
            }
            .animation(Motion.respond, value: selectedRing)
    }

    /// Tapping a ring outlines its day and says what it holds; tapping that day again, or the pith,
    /// lets go. A tap that just misses a thin ring takes the nearest one.
    private func select(at location: CGPoint) {
        let pick = TreeRingView.ring(at: location, in: treeSize, rings: data.rings, shape: shape, tolerance: 12,
                                     reserve: waiting)
            .flatMap { RingSelection.pick(holding: $0, in: data.rings, byDay: true) }
        selectedRing = pick == selectedRing ? nil : pick
        selectedFraction = TreeRingView.fraction(at: location, in: treeSize)
        if pick != nil { hintDone(.tapRing, false) }
    }

    /// Whether there's a day further in (negative) or further out (positive) to step to.
    private func canStep(_ steps: Int) -> Bool {
        guard let selectedRing else { return false }
        return RingSelection.step(from: selectedRing, by: steps, in: data.rings, byDay: true) != selectedRing
    }

    /// The day before (negative) or after (positive) the one picked; the newest, with none picked yet.
    private func step(_ steps: Int) {
        selectedRing = RingSelection.step(from: selectedRing, by: steps, in: data.rings, byDay: true)
    }

    /// The tree grows again from the pith, ring by ring, out to today.
    private func replay() {
        guard !reduceMotion, !data.rings.isEmpty else { return }
        hintDone(.replay, false)
        selectedRing = nil
        let seconds = min(4, 1.6 + Double(data.rings.count) * 0.03)
        withAnimation(.easeInOut(duration: seconds)) { replayClock = replayClock.rounded(.down) + 1 }
    }

    private func highlight(_ group: String?) {
        fadingGroup = highlight
        selectedGroup = group
        selectedRing = nil
        withAnimation(Motion.change) { highlightClock = highlightClock.rounded(.down) + 1 }
    }

    @ViewBuilder
    private var controls: some View {
        if let mode = scope.mode {
            VStack(spacing: compact ? 12 : 20) {
                RecipeLine(mode: mode) { openSettings(mode) }
                lengthPicker
                SlideToBegin {
                    begin(mode, boxTiming, sighTiming, choice.minutes(lengths: lengths, custom: customMinutes))
                }
                // Extra room so a thumb picking a length doesn't land on Begin.
                .padding(.top, compact ? 10 : 20)
            }
        } else if let plan {
            plan
        } else {
            quickBegin
        }
    }

    /// Today's ring, waiting, as wide as the chosen length would grow it: only on a tree that has
    /// rings and none from today. The tree of all practice, and an open sit, go by the last sit's length.
    private var waiting: Double {
        guard !data.rings.isEmpty, merge == nil,
              !data.sources.contains(where: { Calendar.current.isDateInToday($0.date) }) else { return 0 }
        let chosen = scope.mode == nil ? nil : choice.minutes(lengths: lengths, custom: customMinutes).map(Double.init)
        return RingLayout.growthWidth(minutes: chosen ?? data.sources.last.map { $0.minutes.rounded() } ?? 10)
    }

    private var choice: LengthChoice {
        let choice = LengthChoice(slot: lengthSlot)
        return scope.mode.map(choice.available) ?? choice
    }

    /// The four shared lengths, then this practice's own. Picking it shows hour and minute
    /// dials above the lengths, away from Begin, so turning them can't start a sit by accident.
    private var lengthPicker: some View {
        VStack(spacing: 12) {
            if choice == .custom {
                HStack(spacing: 0) {
                    dial("Hours", selection: customPart(\.hours), in: 0...SitLengths.maxHours, unit: String(localized: "h", comment: "The unit after a number of hours, '2 h': a length's picker and the custom length's dial"))
                    dial("Minutes", selection: customPart(\.minutes), in: 0...59, unit: String(localized: "min", comment: "The unit after a number of minutes, '30 min': a length's picker and the custom length's dial"))
                }
                .frame(height: compact ? 96 : 120)
                .transition(.opacity)
            }
            LengthPicker(slot: Binding { choice.slot } set: { lengthSlot = $0 }.animation(), lengths: lengths,
                         custom: customMinutes, offersOpen: scope.mode.map(LengthChoice.offersOpen) ?? false)
            if choice == .open {
                Text("No bell. Sit as long as you like, then tap with two fingers and End sit.")
                    .font(.sans(.footnote))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    // Wraps onto a second line instead of truncating when the controls are short of height.
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
    }

    private func dial(_ title: LocalizedStringKey, selection: Binding<Int>, in values: ClosedRange<Int>,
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

    /// The tree of all practice begins the practice sat last, at its own length: the sit most
    /// likely wanted, one slide away. Its name leads to its page, to choose a length or another practice.
    private var quickBegin: some View {
        VStack(spacing: 20) {
            Button {
                withAnimation(Motion.change) { goTo(quickStart.mode) }
            } label: {
                let length = quickStart.minutes.map(SitLengths.label)
                    ?? String(localized: "open", comment: "A sit with no bell, as its length: under ∞ in a practice's length picker (shown in capitals), and beside the practice on the tree of all practice ('Box breathing · open')")
                let chevron = Image(systemName: "chevron.forward")
                    .font(.sans(.caption2, weight: .semibold))
                    .foregroundStyle(.tertiary)
                let oneLine = HStack(spacing: 6) {
                    Label(practice: quickStart.mode)
                    Text("· \(length)")
                        .monospacedDigit()
                    chevron
                }
                .lineLimit(1)
                // The length goes beneath the practice when a longer name leaves no room beside it.
                // Chosen by measuring rather than with ViewThatFits, which sized the capsule for one
                // line while showing two, so the lines spilled out of it.
                Group {
                    if quickLineWidth + WoodButtonStyle.smallInset * 2 <= quickRoom || quickRoom == 0 {
                        oneLine
                    } else {
                        HStack(spacing: 8) {
                            VStack(spacing: 2) {
                                Label(practice: quickStart.mode)
                                Text(length)
                                    .monospacedDigit()
                            }
                            .multilineTextAlignment(.center)
                            chevron
                        }
                    }
                }
                .background {
                    oneLine.fixedSize().hidden()
                        .onGeometryChange(for: Double.self) { $0.size.width } action: { quickLineWidth = $0 }
                }
            }
            .buttonStyle(.woodQuietSmall)
            .accessibilityLabel("\(quickStart.mode.title), \(quickStart.minutes.map(SitLengths.label) ?? String(localized: "open-ended", comment: "VoiceOver, home, the tree of all practice: the length of the sit it begins, when it has no bell"))")
            .accessibilityHint("Goes to its page, to choose another length. Swipe for another practice.")
            SlideToBegin {
                begin(quickStart.mode, boxTiming, sighTiming, quickStart.minutes)
            }
            .padding(.top, 20)
        }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { quickRoom = $0 }
    }

    /// One chip per group. Tapping one highlights its rings and shows its stats; tapping it again clears.
    private var groupChips: some View {
        let chips = HStack(spacing: 8) {
            ForEach(groups, id: \.group) { stats in
                if let group = stats.group {
                    GroupChip(label: label(for: group), practice: practice(for: group),
                              isSelected: highlight == group) {
                        highlight(highlight == group ? nil : group)
                    }
                }
            }
        }
        // A sideways drag that starts on the row, in the gaps between its chips, or just above or
        // below them stays on the row instead of turning the page to the next practice. It's
        // always a scroll view that gives a little, even when the chips fit, so the drag still
        // answers with a bounce rather than nothing.
        return ScrollView(.horizontal) {
            chips
                .padding(.vertical, Self.chipCatch)
                // Centred while they fit; they scroll edge to edge once they don't.
                .frame(minWidth: max(chipRowWidth - 40, 0))
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.always, axes: .horizontal)
        .contentMargins(.horizontal, 20, for: .scrollContent)
        .onGeometryChange(for: Double.self) { $0.size.width } action: { chipRowWidth = $0 }
        .holdsPages()
        .padding(.horizontal, -20)
        .padding(.vertical, -Self.chipCatch)
        .sensoryFeedback(.selection, trigger: selectedGroup)
    }

    private func label(for group: String) -> String {
        switch scope.mode {
        case nil: SessionMode(rawValue: group)?.title ?? group
        case let mode?: mode.timingLabel(group) ?? group
        }
    }

    /// On the global tree each chip carries its practice's mark, in its wood, which doubles as the legend.
    private func practice(for group: String) -> SessionMode? {
        scope.mode == nil ? SessionMode(rawValue: group) : nil
    }

    /// What the line under the tree says now.
    private var line: TreeLine {
        TreeLine.pick(highlight: highlightLine, welcome: welcome, settled: settledLine, hint: hintLine,
                      totals: totals)
    }

    /// A tapped group's own totals.
    private var highlightLine: String? {
        guard let highlight, let stats = groups.first(where: { $0.group == highlight }) else { return nil }
        return "\(label(for: highlight)) · \(Self.describe(stats))"
    }

    private var totals: String {
        let total = data.total
        guard total.sits > 0 else {
            guard let mode = scope.mode else {
                return String(localized: "Your first ring will grow here.", comment: "Home, under the tree of all practice: no sit kept yet")
            }
            return String(localized: "Your first \(mode.titleInSentence) ring will grow here.", comment: "Home, under a practice's tree: no sit of it kept yet; the practice as named mid-sentence, 'body scan'")
        }
        return Self.describe(total)
    }

    /// Counts on one line, the time they add up to on the next: "1,757 sits · 3,906 returns".
    private static func describe(_ stats: RingStats) -> String {
        "\(Format.count(stats.sits, .sit)) · \(Format.count(stats.returns, .return))\n"
            + Format.practiceTime(minutes: stats.minutes)
    }
}

/// What a tapped ring holds, in a small label beside the spot, above it unless that would run off the top.
/// Arrows either side step to the day before or after.
private struct RingCallout: View {
    let text: String
    let point: CGPoint
    let area: CGSize
    let older: (() -> Void)?
    let newer: (() -> Void)?

    var body: some View {
        CalloutPlacement(point: point) {
            HStack(spacing: 2) {
                arrow("Further in", systemImage: "chevron.backward", action: older)
                Text(text)
                    .font(.sans(.footnote))
                    .multilineTextAlignment(.center)
                    .fixedSize()
                arrow("Further out", systemImage: "chevron.forward", action: newer)
            }
                .padding(.horizontal, 2)
                .padding(.vertical, 4)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Palette.surface)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                }
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Palette.pickInk.opacity(0.35), lineWidth: 1))
            Circle()
                .strokeBorder(Palette.pickInk.opacity(0.9), lineWidth: 2)
                .background(Circle().fill(Palette.pickPaper.opacity(0.85)))
                .frame(width: 14, height: 14)
                .allowsHitTesting(false)
        }
        .frame(width: area.width, height: area.height)
    }

    /// An arrow wide enough for a thumb, faded where there's nowhere further to go.
    private func arrow(_ title: LocalizedStringKey, systemImage: String, action: (() -> Void)?) -> some View {
        Button(title, systemImage: systemImage) { action?() }
            .labelStyle(.iconOnly)
            .font(.sans(.footnote, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(width: 34, height: 38)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .disabled(action == nil)
            .opacity(action == nil ? 0.3 : 1)
    }
}

/// Puts the label just above the point (below, near the top), kept within the tree's width give
/// or take a little, and the marker on the point itself.
private struct CalloutPlacement: Layout {
    var point: CGPoint

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let size = label.sizeThatFits(.unspecified)
        let above = point.y - size.height - 22 > -bounds.height * 0.1
        // Kept within the tree's width, give or take a little; a label wider than the tree, as on a
        // small one, centres on it instead, where clamping both ways would push it off one side.
        let x = size.width > bounds.width + 16 ? bounds.width / 2
            : min(max(point.x, size.width / 2 - 8), bounds.width - size.width / 2 + 8)
        let y = above ? point.y - 18 - size.height / 2 : point.y + 18 + size.height / 2
        label.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), anchor: .center, proposal: ProposedViewSize(size))
        if subviews.count > 1 {
            subviews[1].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), anchor: .center,
                              proposal: .unspecified)
        }
    }
}

/// A living thing moves: the tree swells and settles, barely, at the breath of its page (see
/// `TreeBreath`), so the home screen already moves at the pace the sit will.
private struct Breathing: ViewModifier {
    let active: Bool
    let steps: [TreeBreath.Step]

    func body(content: Content) -> some View {
        if active {
            content
                .keyframeAnimator(initialValue: 1.0, repeating: true) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        for step in steps {
                            CubicKeyframe(step.scale, duration: step.seconds)
                        }
                    }
                }
                // A new timing starts the breath over at its own pace.
                .id(steps)
        } else {
            content
        }
    }
}

private struct GroupChip: View {
    let label: String
    let practice: SessionMode?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let practice {
                    PracticeMark(mode: practice)
                        .frame(width: 14, height: 14)
                }
                Text(label)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .font(.sans(.footnote, weight: .medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(isSelected ? Palette.accent.opacity(0.18) : Color(.secondarySystemFill)))
            .overlay(Capsule().strokeBorder(isSelected ? Palette.accent : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? "Shows every ring again." : "Highlights these rings and shows their totals.")
    }
}

#Preview {
    HomeView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}

#if DEBUG
/// Drives the trees without a finger on the glass, for checking their animations from a script:
/// MEDITARING_DEBUG_TREE="2:select=0,4:replay,9:highlight=box,12:page=box" (seconds after launch;
/// `select` counts rings in from the outside; `explore`, then `zoom=6` and `loupe`, look up close;
/// `open=settings` opens settings, guide, practice, sit, key, stats or intro).
enum DebugTree {
    enum Step {
        case select(Int), replay, highlight(String?), page(String)
        /// Opens the page's tree up close; then zooms in on the ring picked, or shows the magnifier over it.
        case explore, zoom(Double), loupe
    }

    static let step = Notification.Name("debugTreeStep")

    @MainActor
    static func run(page: (String) -> Void, open: (String) -> Void) async {
        guard let script = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_TREE"] else { return }
        var clock = 0.0
        for item in script.split(separator: ",") {
            let parts = item.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2, let at = Double(parts[0]) else { continue }
            try? await Task.sleep(for: .seconds(max(0, at - clock)))
            clock = at
            let action = parts[1].split(separator: "=", maxSplits: 1).map(String.init)
            let arg = action.count > 1 ? action[1] : nil
            switch action[0] {
            case "select": NotificationCenter.default.post(name: step, object: Step.select(Int(arg ?? "0") ?? 0))
            case "replay": NotificationCenter.default.post(name: step, object: Step.replay)
            case "highlight": NotificationCenter.default.post(name: step, object: Step.highlight(arg))
            case "page": withAnimation { page(arg ?? "all") }
            case "explore": NotificationCenter.default.post(name: step, object: Step.explore)
            case "zoom": NotificationCenter.default.post(name: step, object: Step.zoom(Double(arg ?? "4") ?? 4))
            case "loupe": NotificationCenter.default.post(name: step, object: Step.loupe)
            case "open": open(arg ?? "")
            default: break
            }
        }
    }
}
#endif
