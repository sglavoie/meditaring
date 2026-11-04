import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Sit.startedAt) private var sits: [Sit]
    @State private var session = SessionController()
    @State private var showingGuide = false
    @AppStorage("sessionMinutes") private var minutes = 5

    private var rings: [TreeRing] {
        RingLayout.rings(for: sits.filter { $0.sitSeconds >= Sit.minimumSeconds }.map(\.ringSource))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Spacer(minLength: 0)
                TreeRingView(rings: rings)
                    .padding(.horizontal, 24)
                Text(caption)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
                Picker("Length", selection: $minutes) {
                    ForEach([3, 5, 10, 15], id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.segmented)
                Button {
                    session.begin(minutes: minutes, context: context)
                } label: {
                    Text("Begin")
                        .font(.title3.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(20)
            .navigationTitle("Meditaring")
            .toolbar {
                Button("How it works", systemImage: "questionmark.circle") { showingGuide = true }
            }
            .sheet(isPresented: $showingGuide) { GuideView() }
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

    private var caption: String {
        let grown = rings.filter { $0.kind == .growth }
        guard !grown.isEmpty else { return "Your first ring will grow here." }
        let returns = grown.reduce(0) { $0 + $1.marks.count }
        let minutes = max(1, Int((sits.reduce(0) { $0 + $1.sitSeconds } / 60).rounded()))
        return "\(grown.count) \(grown.count == 1 ? "ring" : "rings") · \(minutes) \(minutes == 1 ? "minute" : "minutes") · \(returns) \(returns == 1 ? "return" : "returns")"
    }
}

#Preview {
    HomeView().modelContainer(for: Sit.self, inMemory: true)
}
