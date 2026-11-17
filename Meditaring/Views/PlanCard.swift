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
                Text(step.title)
                    .textCase(.uppercase)
                    .font(.sans(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if done {
                    doneText(step)
                } else {
                    open(step)
                }
            case .complete:
                Text("STARTING PLAN")
                    .font(.sans(.caption, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Four weeks of sitting, and the plan is complete. From here, sit with any practice, for as long as feels right.")
                    .font(.sans(.callout))
                Button("Close the plan", action: close)
                    .font(.sans(.callout, weight: .medium))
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
        // The length goes beneath the practice when a longer name leaves no room beside it.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                practiceChoice(fixed: fixed, mode: mode)
                Text("· \(SitLengths.label(step.minutes))")
                    .monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 4) {
                practiceChoice(fixed: fixed, mode: mode)
                Text(SitLengths.label(step.minutes))
                    .monospacedDigit()
            }
        }
        .font(.sans(.headline))
        Text(step.note)
            .font(.sans(.callout))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        SlideToBegin(planDay: step.number) { begin(mode, step.minutes) }
            .padding(.top, 6)
    }

    /// Today's practice, or a menu of them on a day that leaves the choice open.
    @ViewBuilder
    private func practiceChoice(fixed: SessionMode?, mode: SessionMode) -> some View {
        if fixed != nil {
            Label(practice: mode)
        } else {
            Menu {
                Picker("Practice", selection: Binding { mode } set: { chosen = $0 }) {
                    ForEach(practices.enabled) { mode in
                        Label { Text(mode.title) } icon: { PracticeMark.image(mode) }.tag(mode)
                    }
                }
            } label: {
                Label(practice: mode)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.sans(.caption))
            }
            .accessibilityHint("Chooses the practice for today's sit.")
        }
    }

    @ViewBuilder
    private func doneText(_ step: StartingPlan.Step) -> some View {
        Text("Today is sat. A ring has grown.")
            .font(.sans(.headline))
        Text(tomorrow(after: step))
            .font(.sans(.callout))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// What the next day of the plan holds, whenever it's sat.
    private func tomorrow(after step: StartingPlan.Step) -> String {
        guard step.number < StartingPlan.totalDays else {
            return String(localized: "That was the last day of the plan. Next time, it's yours to shape.", comment: "Home, the starting plan's card, once today's sit is done: what the next day holds: the plan's last day was sat")
        }
        let next = StartingPlan.step(step.number + 1)
        let length = SitLengths.label(next.minutes)
        let longer = next.minutes > step.minutes
        guard let mode = next.mode(among: practices) else {
            return longer
                ? String(localized: "Next time: any practice, a little longer: \(length). Any other sit today is just for you.", comment: "Home, the starting plan's card, once today's sit is done: what the next day holds, a longer sit with any practice; the length ('10 min')")
                : String(localized: "Next time: any practice, \(length). Any other sit today is just for you.", comment: "Home, the starting plan's card, once today's sit is done: what the next day holds, any practice; the length ('5 min')")
        }
        let practice = mode.titleInSentence
        return longer
            ? String(localized: "Next time: \(practice), a little longer: \(length). Any other sit today is just for you.", comment: "Home, the starting plan's card, once today's sit is done: what the next day holds; the practice as named mid-sentence ('body scan') and the length ('10 min'), a longer sit")
            : String(localized: "Next time: \(practice), \(length). Any other sit today is just for you.", comment: "Home, the starting plan's card, once today's sit is done: what the next day holds; the practice as named mid-sentence ('body scan') and the length ('10 min')")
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
