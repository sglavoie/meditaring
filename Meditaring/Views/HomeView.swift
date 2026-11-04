import SwiftData
import SwiftUI

/// Which tree a home page shows: every sit, or the sits of one mode.
enum TreeScope: Hashable {
    case all
    case mode(SessionMode)

    static let pages: [TreeScope] = [.all] + SessionMode.allCases.map(TreeScope.mode)

    var mode: SessionMode? {
        if case .mode(let mode) = self { mode } else { nil }
    }

    var title: String { mode?.title ?? "All practice" }

    /// For `@AppStorage`, which can't hold an enum with associated values.
    var storageKey: String { mode?.rawValue ?? "all" }

    init(storageKey: String) {
        self = SessionMode(rawValue: storageKey).map(TreeScope.mode) ?? (storageKey == "all" ? .all : .mode(.default))
    }
}

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @State private var session = SessionController()
    @State private var guide: GuideTopic?
    /// The app opens on the page last used, the default mode the first time.
    @AppStorage("homePage") private var page = SessionMode.default.rawValue

    private var scope: Binding<TreeScope> {
        Binding { TreeScope(storageKey: page) } set: { page = $0.storageKey }
    }

    var body: some View {
        NavigationStack {
            TabView(selection: scope) {
                ForEach(TreeScope.pages, id: \.self) { scope in
                    TreePage(scope: scope, sits: sits) { mode, pattern, minutes in
                        session.begin(mode: mode, pattern: pattern, minutes: minutes, context: context)
                    }
                    .tag(scope)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .navigationTitle("Meditaring")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                let scope = TreeScope(storageKey: page)
                Button("How \(scope.mode?.title.lowercased() ?? "it") works", systemImage: "questionmark.circle") {
                    guide = GuideTopic(mode: scope.mode)
                }
            }
            .sheet(item: $guide) { GuideView(mode: $0.mode) }
            .fullScreenCover(isPresented: .constant(session.isPresented)) {
                SessionView(session: session)
            }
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
    let begin: (SessionMode, BreathPattern?, Int) -> Void
    private let sits: [Sit]
    @AppStorage private var minutes: Int
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()
    @State private var showingSettings = false

    init(scope: TreeScope, sits: [Sit], begin: @escaping (SessionMode, BreathPattern?, Int) -> Void) {
        self.scope = scope
        self.begin = begin
        let grown = sits.filter { $0.sitSeconds >= Sit.minimumSeconds }
        self.sits = scope.mode.map { mode in grown.filter { $0.mode == mode } } ?? grown
        // Each mode remembers its own length.
        _minutes = AppStorage(wrappedValue: 5, "sessionMinutes.\(scope.storageKey)")
    }

    private var rings: [TreeRing] {
        RingLayout.rings(for: sits.map(\.ringSource), marksGaps: scope == .all)
    }

    var body: some View {
        VStack(spacing: 24) {
            Label(scope.title, systemImage: scope.mode?.symbol ?? "tree")
                .font(.title3.weight(.medium))
            Spacer(minLength: 0)
            TreeRingView(rings: rings)
                .padding(.horizontal, 24)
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
                    begin(mode, mode.pattern(box: boxTiming), minutes)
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

    private var caption: String {
        let grown = rings.filter { $0.kind == .growth }
        guard !grown.isEmpty else {
            return scope.mode == nil ? "Your first ring will grow here." : "Your first \(scope.title.lowercased()) ring will grow here."
        }
        let returns = grown.reduce(0) { $0 + $1.marks.count }
        let minutes = max(1, Int((sits.reduce(0) { $0 + $1.sitSeconds } / 60).rounded()))
        return "\(grown.count) \(grown.count == 1 ? "ring" : "rings") · \(minutes) \(minutes == 1 ? "minute" : "minutes") · \(returns) \(returns == 1 ? "return" : "returns")"
    }
}

#Preview {
    HomeView().modelContainer(for: Sit.self, inMemory: true)
}
