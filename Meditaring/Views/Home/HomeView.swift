import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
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
    @AppStorage(SessionController.hapticsOnlyKey) private var storedHapticsOnly = false
    /// Haptics only, where the device has haptics to carry it.
    private var hapticsOnly: Bool { storedHapticsOnly && Hardware.hasHaptics }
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
    /// The trees the first drawing laid out, before `forest` was grown, kept for growing it: on a
    /// cold start that's the same sits a moment later, and laying years of them out twice holds up
    /// the opening ripple. Kept out of observation, since it's filled while the body is drawn.
    @State private var firstTrees = FirstTrees()
    /// When `forest` was last grown: the sapwood follows the calendar, so coming back on another
    /// day grows it again, but coming back the same day (or the app opening) needn't.
    @State private var forestGrownAt: Date?
    /// Where each page's tree sits on screen, so a sit's summary can carry its tree back to it.
    /// Kept out of observation: it changes with every frame of a swipe.
    @State private var treeFrames = TreeFrames()
    /// Where the tree on screen sits, in global coordinates: the lamp's pool lies beneath it, and the
    /// Mac's arrows sit beside it.
    @State private var treeFrame: CGRect?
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
    private var lastSit: Sit? { HomeState(sits: sits).lastSit }

    /// What home decides now: the welcome, the hint, the plan's day, undo and the year to tell.
    /// Worked out again whenever the app comes to the front, so it follows the calendar.
    private var home: HomeState {
        _ = scenePhase
        let open: [(Bool, HomeState.Cover)] = [
            (session.isPresented, .sit), (showingIntro, .intro), (guide != nil, .guide), (showingSettings, .settings),
            (editingSit != nil, .lastSit), (practiceSettings != nil, .practiceSettings), (statsScope != nil, .stats),
            (exploreScope != nil, .explore), (showingKey, .key), (yearShown != nil, .year),
        ]
        return HomeState(sits: sits, covers: Set(open.filter(\.0).map(\.1)), planStarted: planStarted,
                         hintsSeen: hintsSeen, hintShownAt: hintShownAt, yearsCelebrated: yearsCelebrated,
                         reduceMotion: reduceMotion)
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
    private func treePage(_ scope: TreeScope, at index: Int, of pages: [TreeScope], home: HomeState) -> TreePage {
        let onScreen = scope == self.scope.wrappedValue
        let neighbours = (left: index > 0 ? TrunkShape.of(pages[index - 1].mode) : nil,
                          right: index + 1 < pages.count ? TrunkShape.of(pages[index + 1].mode) : nil)
        return TreePage(scope: scope, data: tree(scope), welcome: home.welcome,
                        openSettings: { practiceSettings = $0 },
                        mergeSince: onScreen ? mergeSince : nil,
                        mergeShown: { mergeSince = nil },
                        hint: onScreen ? home.hint : nil,
                        hintDone: { hintDone($0, told: $1) },
                        neighbours: neighbours,
                        frames: treeFrames,
                        showStats: { statsScope = scope }, explore: { exploreScope = scope },
                        plan: home.planToday.map(planCard), begin: { beginSit(mode: $0, box: $1, sigh: $2, minutes: $3) },
                        turnPage: { step in
                            let next = index + step
                            guard pages.indices.contains(next) else { return }
                            withAnimation(Motion.change) { self.scope.wrappedValue = pages[next] }
                        },
                        treeSettled: { frame in
                            if onScreen, treeFrame != frame { treeFrame = frame }
                        })
    }

    private func tree(_ scope: TreeScope) -> TreeData {
        if let tree = forest[scope] ?? firstTrees.trees[scope] { return tree }
        let tree = TreeData(scope: scope, sits: sits)
        if firstTrees.trees.isEmpty { firstTrees.prints = sits.map(SitPrint.init) }
        firstTrees.trees[scope] = tree
        return tree
    }

    /// Lays every tree out again, practices that are off included, so turning one on is instant.
    private func growForest() {
        let scopes = [TreeScope.all] + SessionMode.allCases.map(TreeScope.mode)
        // The first growth, straight after the first drawing, takes the trees it already laid out,
        // as long as the sits are still the ones they were laid out from.
        let ready = forest.isEmpty && firstTrees.prints == sits.map(SitPrint.init) ? firstTrees.trees : [:]
        firstTrees.trees = [:]
        firstTrees.prints = []
        forest = Dictionary(uniqueKeysWithValues: scopes.map { ($0, ready[$0] ?? TreeData(scope: $0, sits: sits)) })
        forestGrownAt = .now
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
        let home = self.home
        NavigationStack {
            TabView(selection: scope) {
                ForEach(Array(pages.enumerated()), id: \.element) { index, scope in
                    treePage(scope, at: index, of: pages, home: home)
                    .tag(scope)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // The lamp's pool lies behind the pages rather than on them: a page clips at its top edge,
            // which cut the light off in a straight line under the toolbar.
            .background {
                ZStack {
                    Palette.background
                    if let treeFrame {
                        GeometryReader { proxy in
                            let origin = proxy.frame(in: .global).origin
                            LampPool()
                                .frame(width: treeFrame.width, height: treeFrame.height)
                                .position(x: treeFrame.midX - origin.x, y: treeFrame.midY - origin.y)
                        }
                        .opacity(1 - sunset)
                    }
                }
                .ignoresSafeArea()
            }
            // The dots sit down in the home indicator's strip rather than above it.
            .ignoresSafeArea(edges: .bottom)
            // A mouse can't swipe the pages on a Mac: arrows at the sides, and the tree can be
            // dragged (TreePage's `turnPage`).
            .overlay {
                if Hardware.isMac {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .global)
                        PageArrows(pages: pages, selection: scope)
                            .position(x: frame.width / 2, y: (treeFrame?.midY ?? frame.midY) - frame.minY)
                    }
                }
            }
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
                    let lastSit = lastSit
                    TreeMenu(scope: scope, data: tree(scope), hasLastSit: lastSit != nil,
                             explore: { exploreScope = scope; hintDone(.explore, told: false) },
                             openLastSit: { editingSit = lastSit }, openKey: { showingKey = true },
                             openGuide: { guide = GuideTopic(mode: scope.mode) })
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
            .shakeToUndoSit(session: session) { self.home.offersUndo }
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
                if !(forestGrownAt.map(Calendar.current.isDateInToday) ?? false) { growForest() }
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

    /// On the first look after an anniversary of the first sit, that year is told: once, and
    /// only within a month of it, with nothing else open and no sit under way.
    private func offerYear() {
        guard yearShown == nil else { return }
        #if DEBUG
        // MEDITARING_DEBUG_YEAR=1 tells that year at launch, whatever the calendar says.
        let forced = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_YEAR"].flatMap(Int.init)
        #else
        let forced: Int? = nil
        #endif
        let home = self.home
        guard let year = home.yearToOffer(forced: forced) else { return }
        let tree = TreeData(scope: .all, sits: home.kept.filter { $0.startedAt < year.end }, now: year.end)
        Task {
            // After the opening ripple, onto a quiet home screen.
            try? await Task.sleep(for: .seconds(1.8))
            guard self.home.offersUndo, !session.isPresented, yearShown == nil else { return }
            yearsCelebrated = max(yearsCelebrated, year.number)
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
    private func planCard(_ today: StartingPlan.Today) -> PlanCard {
        PlanCard(today: today, practices: practices, lastMode: lastSit?.mode,
                 begin: { beginSit(mode: $0, box: boxTiming, sigh: sighTiming, minutes: $1) },
                 close: { withAnimation { planStarted = 0 } })
    }

    /// Begins a sit asked for from Siri, Shortcuts, the Action button or Control Center: the
    /// practice it named, else the one on screen, else the one sat last, at that practice's length.
    private func beginRequestedSit() {
        guard !session.isPresented, !showingIntro, let request = PendingSit.take() else { return }
        let mode = request.practice.flatMap(SessionMode.init(rawValue:)) ?? scope.wrappedValue.mode
            ?? lastSit?.mode ?? .default
        let key = TreeScope.mode(mode).storageKey
        let minutes = request.minutes.map(SitLengths.clamped) ?? LengthChoice.savedMinutes(for: mode)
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
                              scanPattern: ScanPattern.saved(defaults: defaults),
                              sweepMinutes: SweepMinutes.saved(defaults: defaults),
                              mettaClose: MettaClose.saved(mode, defaults: defaults),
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
        // On silent, the sit would still play aloud: it offers to keep to haptics this once. With no
        // haptics to offer, or no silent switch, it just begins.
        guard !hapticsOnly, Hardware.hasHaptics else { return start(hapticsOnly) }
        checkingSilentSwitch = true
        Task {
            let silent = await SilentSwitch.isOn()
            checkingSilentSwitch = false
            if silent { silentSwitchOffer = SilentSwitchOffer(start: start) } else { start(false) }
        }
    }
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

private struct GuideTopic: Identifiable {
    var mode: SessionMode?
    var id: String { mode?.rawValue ?? "all" }
}

#Preview {
    HomeView().modelContainer(for: [Sit.self, WhyEntry.self], inMemory: true)
}

/// The trees a first drawing of home laid out (see `HomeView.firstTrees`).
private final class FirstTrees {
    var trees: [TreeScope: TreeData] = [:]
    /// The sits they were laid out from.
    var prints: [SitPrint] = []
}
