import SwiftData
import SwiftUI

/// Which tree a home page shows: every sit, or the sits of one mode.
enum TreeScope: Hashable {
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
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @State private var session = SessionController()
    @State private var guide: GuideTopic?
    @State private var showingSettings = false
    @State private var editingSit: Sit?
    @State private var editingBoxTiming = false
    @AppStorage(PracticeSet.storageKey) private var practices = PracticeSet()
    @AppStorage(SessionController.hapticsOnlyKey) private var hapticsOnly = false
    /// The app opens on the page last used, the default mode the first time.
    @AppStorage("homePage") private var page = SessionMode.default.rawValue

    private var scope: Binding<TreeScope> {
        Binding { TreeScope(storageKey: page, practices: practices) } set: { page = $0.storageKey }
    }

    /// The latest sit that grew a ring, which can be corrected or deleted.
    private var lastSit: Sit? {
        sits.last { $0.sitSeconds >= Sit.minimumSeconds }
    }

    /// Shaking offers to undo or redo only from the trees themselves, with nothing open over them.
    private var canOfferUndo: Bool {
        !session.isPresented && guide == nil && !showingSettings && editingSit == nil && !editingBoxTiming
    }

    var body: some View {
        NavigationStack {
            TabView(selection: scope) {
                ForEach(TreeScope.pages(for: practices), id: \.self) { scope in
                    TreePage(scope: scope, sits: sits, editingBoxTiming: $editingBoxTiming) { mode, box, minutes in
                        session.begin(mode: mode, box: box, minutes: minutes, hapticsOnly: hapticsOnly,
                                      context: context)
                    }
                    .tag(scope)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                let scope = scope.wrappedValue
                if scope == .all {
                    ToolbarItem(placement: .topBarLeading) {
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
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(item: $editingSit) { LastSitView(sit: $0) }
            .fullScreenCover(isPresented: .constant(session.isPresented)) {
                SessionView(session: session)
            }
            .shakeToUndoSit(session: session) { canOfferUndo }
            .alert("Something went wrong", isPresented: .constant(session.errorMessage != nil)) {
                Button("OK") { session.errorMessage = nil }
            } message: {
                Text(session.errorMessage ?? "")
            }
        }
    }
}

private struct GuideTopic: Identifiable {
    var mode: SessionMode?
    var id: String { mode?.rawValue ?? "all" }
}

/// One tree and its stats. A mode's page can also start a sit in that mode.
private struct TreePage: View {
    let scope: TreeScope
    let begin: (SessionMode, BoxTiming, Int) -> Void
    private let sources: [RingSource]
    @AppStorage private var minutes: Int
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @Binding private var showingSettings: Bool
    /// The group whose rings stand out; the others fade back.
    @State private var selectedGroup: String?

    init(scope: TreeScope, sits: [Sit], editingBoxTiming: Binding<Bool>,
         begin: @escaping (SessionMode, BoxTiming, Int) -> Void) {
        self.scope = scope
        _showingSettings = editingBoxTiming
        self.begin = begin
        let grown = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
        // The global tree groups rings by mode; a mode's tree groups them by timing.
        sources = switch scope.mode {
        case nil: grown.map { $0.ringSource(group: $0.mode.rawValue) }
        case let mode?: grown.filter { $0.mode == mode }
            .map { $0.ringSource(group: $0.timing.isEmpty ? nil : $0.timing) }
        }
        // Each mode remembers its own length.
        _minutes = AppStorage(wrappedValue: 5, "sessionMinutes.\(scope.storageKey)")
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
            Spacer(minLength: 0)
            TreeRingView(rings: rings, highlight: highlight)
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
        // Room for the page dots.
        .padding(.bottom, 52)
    }

    @ViewBuilder
    private var controls: some View {
        if let mode = scope.mode {
            VStack(spacing: 20) {
                settings(for: mode)
                Picker("Length", selection: $minutes) {
                    ForEach([3, 5, 10, 15], id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.segmented)
                Button {
                    begin(mode, boxTiming, minutes)
                } label: {
                    Text("Begin")
                        .font(.title3.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            }
        } else {
            Text("Swipe to a practice to begin a sit.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(minHeight: 96)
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
        case .natural, .cyclicSigh:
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
    HomeView().modelContainer(for: Sit.self, inMemory: true)
}
