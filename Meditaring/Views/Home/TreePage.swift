import SwiftUI

/// One tree and its stats. A mode's page can also start a sit in that mode.
///
/// The tree breathes, barely; a tap on a ring says what it holds; holding the tree replays its
/// growth from the pith; and as the page is swiped its outline melts into the next practice's.
struct TreePage: View {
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
    /// Goes to the page before (-1) or after (1), for dragging the tree with a mouse on a Mac,
    /// where the pages don't follow one.
    let turnPage: (Int) -> Void
    /// Told where the tree is, in global coordinates, once the page is at rest: home lays the
    /// lamp's pool beneath it, and the Mac's arrows beside it.
    let treeSettled: (CGRect) -> Void
    @AppStorage(SitLengths.storageKey) private var lengths = SitLengths()
    @AppStorage private var lengthSlot: Int
    @AppStorage private var customMinutes: Int
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @AppStorage(SighTiming.storageKey) private var sighTiming = SighTiming()
    /// Body scan's pattern, read here because a scan that sweeps can be open-ended.
    @AppStorage(ScanPattern.storageKey) private var scanPattern = ScanPattern.default
    /// Opens a practice's own settings, from the line that says what its sit will be.
    let openSettings: (SessionMode) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.woodSunset) private var sunset
    /// The group whose rings stand out; the others fade back.
    @State private var selectedGroup: String?
    /// The group that stood out before, while the change fades through.
    @State private var fadingGroup: String?
    @State private var highlightClock = 0.0
    @State private var replayClock = 0.0
    #if DEBUG
    /// Bumped by `MEDITARING_DEBUG_TREE`'s `slide`, to slide the knob without a finger.
    @State private var debugSlide = 0
    #endif
    /// The ring tapped to see what it holds, or every ring of the day tapped.
    @State private var selectedRing: ClosedRange<Int>?
    /// How far round the tree it was tapped, for the label that says what it holds.
    @State private var selectedFraction = 0.6
    @State private var treeSize = CGSize.zero
    /// How far the page is swiped off centre, as a fraction of its width: negative to the left.
    @State private var slide = 0.0
    /// How far a mouse has dragged the tree, which follows it a little before the page turns.
    @State private var dragNudge = 0.0
    /// A short page, as on iPhone Duo's outer display or a small iPhone: the rows close up so the
    /// title, the tree's line and the controls all keep their room.
    @State private var compact = false
    /// Rings going into the heartwood, and when they began to.
    @State private var merge: (plan: HeartwoodMerge, start: Date)?
    /// Names a month that has just settled into the heartwood, for a few seconds.
    @State private var settledLine: String?
    /// A hint being told, in place of the totals, for a few seconds.
    @State private var hintLine: TreeHint?
    /// Ticks under a finger stroked across the rings.
    @State private var ringFeel = RingFeel()

    static let mergeSeconds = 2.6
    /// The least height the tree keeps at the largest text sizes.
    static let smallestTree = 120.0
    /// The same on a short page, such as the iPhone Duo's outer display, where the plan's card and
    /// a longer translated line need the room.
    static let smallestCompactTree = 72.0
    /// Below this page height the rows close up (`compact`). An iPhone 18 Pro's page is about 760.
    nonisolated static let compactHeight = 680.0

    init(scope: TreeScope, data: TreeData, welcome: String?, openSettings: @escaping (SessionMode) -> Void,
         mergeSince: Date?, mergeShown: @escaping () -> Void,
         hint: TreeHint? = nil, hintDone: @escaping (TreeHint, Bool) -> Void = { _, _ in },
         neighbours: (left: TrunkShape?, right: TrunkShape?), frames: TreeFrames, showStats: @escaping () -> Void,
         explore: @escaping () -> Void, plan: PlanCard?, begin: @escaping (SessionMode, BoxTiming, SighTiming, Int?) -> Void,
         turnPage: @escaping (Int) -> Void = { _ in }, treeSettled: @escaping (CGRect) -> Void = { _ in }) {
        self.scope = scope
        self.turnPage = turnPage
        self.treeSettled = treeSettled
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
        self.begin = begin
        // Each mode remembers which length it picked, and its own custom length.
        // The first time, it starts from the length it kept before lengths could be set.
        let start = LengthChoice.migrating(
            minutes: UserDefaults.standard.object(forKey: "sessionMinutes.\(scope.storageKey)") as? Int)
        _lengthSlot = AppStorage(wrappedValue: start.slot, LengthChoice.storageKey(scope.storageKey))
        _customMinutes = AppStorage(wrappedValue: start.custom, LengthChoice.customKey(scope.storageKey))
    }

    private var groups: [RingStats] { data.groups }

    /// Whether the page has something to begin under the tree: a practice's page, or the plan's day.
    private var begins: Bool { scope.mode != nil || plan != nil }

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
                // With nothing to begin beneath it, the tree of all practice takes the room.
                .padding(.horizontal, begins ? 24 : 0)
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
            // Shown as well as told: the tree grows again once on its own while its line is there.
            if hint == .replay { replay() }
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
            case .slide: debugSlide += 1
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

    /// Dragging the tree sideways with a mouse turns the page as a swipe does on glass: far enough,
    /// or flung, it goes to the next tree that way; short of it, the tree settles back.
    private var mouseDrag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { drag in
                guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                dragNudge = drag.translation.width * 0.25
            }
            .onEnded { drag in
                let width = drag.translation.width, flung = drag.predictedEndTranslation.width
                let sideways = abs(width) > abs(drag.translation.height)
                withAnimation(Motion.respond) { dragNudge = 0 }
                guard sideways, abs(width) > 60 || abs(flung) > 160 else { return }
                turnPage(width < 0 ? 1 : -1)
            }
    }

    private func treeRings(_ rings: [TreeRing]) -> some View {
        TreeRingView(rings: rings, highlight: highlight, fadingHighlight: fadingGroup,
                     highlightClock: highlightClock, replayClock: replayClock, selected: selectedRing, shape: shape,
                     lifelike: true, castsShadow: false, waiting: waiting, oneWood: data.oneWood,
                     waitingBreath: TreeBreath.steps(mode: scope.mode, sigh: sighTiming, box: boxTiming))
            .animation(Motion.change, value: waiting)
            // An object on the page: its edge below the face, its shadow cast away from the light.
            // Before the light, which blends onto the slice as drawn: inside the shadow's group,
            // its blend modes had nothing beneath them and painted the face white.
            .modifier(SliceDepth(rings: data.rings, shape: shape, reserve: waiting, sunset: sunset))
            .overlay { WoodSheen(rings: data.rings, shape: shape, sunset: sunset, reserve: waiting) }
            .modifier(Breathing(active: !reduceMotion,
                                steps: TreeBreath.steps(mode: scope.mode, sigh: sighTiming, box: boxTiming)))
            // Outside the breath: measured inside it, the frame changed with every frame of the
            // swell, and each change redrew all of home, toolbar menu included, so its taps missed.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                treeSize = frame.size
                // Only at rest, where a summary would carry its tree back to.
                if abs(slide) < 0.001 {
                    frames[scope] = frame
                    treeSettled(frame)
                }
            }
            .offset(x: dragNudge)
            .contentShape(Circle())
            .onTapGesture { location in select(at: location) }
            .simultaneousGesture(mouseDrag, isEnabled: Hardware.isMac)
            // Alongside the page's swipe, which carries the tree with the finger, so swiping feels
            // nothing and stroking across the wood feels each ring.
            .simultaneousGesture(feelDrag, isEnabled: Hardware.hasHaptics)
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

    /// A finger stroked over the slice feels each ring it crosses, and the bark at its edge.
    private var feelDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { drag in
                let location = drag.location
                let spot: RingFeel.Spot
                if !TreeRingView.outline(in: treeSize, rings: data.rings, shape: shape, reserve: waiting).contains(location) {
                    spot = .off
                } else if let ring = TreeRingView.ring(at: location, in: treeSize, rings: data.rings, shape: shape,
                                                       reserve: waiting) {
                    spot = .ring(ring)
                } else {
                    spot = .pith
                }
                ringFeel.feel(spot, rings: data.rings)
            }
            .onEnded { _ in ringFeel.end() }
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
                #if DEBUG
                .debugSliding(debugSlide)
                #endif
                // Extra room so a thumb picking a length doesn't land on Begin.
                .padding(.top, compact ? 10 : 20)
            }
            .controlWidth()
        } else if let plan {
            plan
                .controlWidth()
        }
        // Otherwise the tree of all practice begins nothing: it's every practice together, not a
        // sit of its own. A sit begins on a practice's page.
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
        return scope.mode.map { choice.available(for: $0, scan: scanPattern) } ?? choice
    }

    /// The four shared lengths, then this practice's own, with dials for its own length.
    private var lengthPicker: some View {
        HomeLengthPicker(choice: choice, slot: Binding { choice.slot } set: { lengthSlot = $0 }.animation(),
                         customMinutes: $customMinutes, lengths: lengths,
                         offersOpen: scope.mode.map { LengthChoice.offersOpen($0, scan: scanPattern) } ?? false, compact: compact)
    }

    /// One chip per group. Tapping one highlights its rings and shows its stats; tapping it again clears.
    private var groupChips: some View {
        GroupChips(items: groups.compactMap { stats in
            stats.group.map { GroupChips.Item(group: $0, label: label(for: $0), practice: practice(for: $0)) }
        }, highlight: highlight) { group in
            highlight(highlight == group ? nil : group)
        }
        .sensoryFeedback(.selection, trigger: selectedGroup)
    }

    private func label(for group: String) -> String {
        switch scope.mode {
        case nil: SessionMode(rawValue: group)?.title ?? group
        // A box timing that's one of the presets goes by the preset's name, as its settings call it.
        case .box?: BoxTiming(rawValue: group).flatMap(BoxPreset.matching)?.title ?? SessionMode.box.timingLabel(group) ?? group
        case let mode?: mode.timingLabel(group) ?? group
        }
    }

    /// On the global tree each chip carries its practice's mark, in its wood, which doubles as the legend.
    private func practice(for group: String) -> SessionMode? {
        scope.mode == nil ? SessionMode(rawValue: group) : nil
    }

    /// What the line under the tree says now.
    private var line: TreeLine {
        let highlighted = highlight.flatMap { highlight in
            groups.first { $0.group == highlight }.map { (label: label(for: highlight), stats: $0) }
        }
        return HomeState.treeLine(highlight: highlighted, welcome: welcome, settled: settledLine, hint: hintLine,
                                  total: data.total, mode: scope.mode)
    }
}
