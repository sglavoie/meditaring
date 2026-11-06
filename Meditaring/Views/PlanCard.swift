import SwiftUI

/// Today's day of the starting plan, on the tree of all practice: what to sit and one thing to
/// bring to it, begun straight from here. Once today is sat, it says what tomorrow holds.
struct PlanCard: View {
    let today: StartingPlan.Today
    let practices: PracticeSet
    /// The practice an open day starts on: the one sat last, if it's still on.
    let lastMode: SessionMode?
    let begin: (SessionMode, Int) -> Void
    /// Puts the plan away, once it's complete.
    let close: () -> Void
    /// The practice chosen for a day that leaves the choice open.
    @State private var chosen: SessionMode?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch today {
            case .step(let step, let done):
                Text(step.title.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                if done {
                    doneText(step)
                } else {
                    open(step)
                }
            case .complete:
                Text("STARTING PLAN")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("Four weeks of sitting, and the plan is complete. From here, sit with any practice, for as long as feels right.")
                    .font(.callout)
                Button("Close the plan", action: close)
                    .font(.callout.weight(.medium))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Palette.surface))
    }

    @ViewBuilder
    private func open(_ step: StartingPlan.Step) -> some View {
        let fixed = step.mode(among: practices)
        let mode = fixed ?? chosen ?? defaultChoice
        HStack(spacing: 6) {
            if fixed != nil {
                Label(mode.title, systemImage: mode.symbol)
            } else {
                Menu {
                    Picker("Practice", selection: Binding { mode } set: { chosen = $0 }) {
                        ForEach(practices.enabled) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                } label: {
                    Label(mode.title, systemImage: mode.symbol)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                }
                .accessibilityHint("Chooses the practice for today's sit.")
            }
            Text("· \(SitLengths.label(step.minutes))")
                .monospacedDigit()
        }
        .font(.headline)
        Text(step.note)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        Button {
            begin(mode, step.minutes)
        } label: {
            Text("Begin day \(step.number)")
                .font(.title3.weight(.medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .padding(.top, 6)
    }

    @ViewBuilder
    private func doneText(_ step: StartingPlan.Step) -> some View {
        Text("Today is sat. A ring has grown.")
            .font(.headline)
        Text(tomorrow(after: step))
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// What the next day of the plan holds, whenever it's sat.
    private func tomorrow(after step: StartingPlan.Step) -> String {
        guard step.number < StartingPlan.totalDays else {
            return "That was the last day of the plan. Next time, it's yours to shape."
        }
        let next = StartingPlan.step(step.number + 1)
        let what = next.mode(among: practices).map { "\($0.title.lowercased()), " } ?? "any practice, "
        let longer = next.minutes > step.minutes ? "a little longer: " : ""
        return "Next time: \(what)\(longer)\(SitLengths.label(next.minutes)). Any other sit today is just for you."
    }

    private var defaultChoice: SessionMode {
        if let lastMode, practices.isEnabled(lastMode) { return lastMode }
        return practices.isEnabled(.default) ? .default : practices.enabled.first ?? .default
    }
}

#Preview {
    VStack {
        PlanCard(today: .step(StartingPlan.step(3), done: false), practices: PracticeSet(), lastMode: nil,
                 begin: { _, _ in }, close: {})
        PlanCard(today: .step(StartingPlan.step(7), done: true), practices: PracticeSet(), lastMode: nil,
                 begin: { _, _ in }, close: {})
    }
    .padding()
}
