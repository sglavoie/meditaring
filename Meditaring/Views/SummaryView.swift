import SwiftUI

struct SummaryView: View {
    let summary: SitSummary
    let onRate: (Mood) -> Void
    let onUndo: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text(summary.completed ? "A ring has grown" : "Sit ended")
                .font(.title.weight(.light))
            Text(details)
                .foregroundStyle(.secondary)
            Text(returnsLine)
                .font(.title3)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            if summary.asksMood {
                mood
            }
            if summary.completed && summary.mode.pattern() != nil && summary.extraMinutes * 60 < 1 {
                Text("Let your breath find its own pace again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let pauses = Format.pauses(summary.pauses) {
                Text(pauses)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if summary.endedAtOvertimeLimit {
                Text("Sat \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, so the sit ended on its own and was kept.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            if summary.endedWhilePaused {
                Text(summary.saved ? "Paused for 30 minutes, so the sit ended on its own and was kept."
                                   : "Paused for 30 minutes, so the sit ended on its own.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            if !summary.saved {
                Text("Too short to keep, so no ring grew.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(spacing: 16) {
                if summary.canUndo {
                    Button("Undo sit", systemImage: "arrow.uturn.backward", action: onUndo)
                        .accessibilityHint("Removes this sit and its ring, for a sit started by mistake.")
                }
                Button("Done", action: onDone)
                    .buttonStyle(.bordered)
            }
            .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.background.ignoresSafeArea())
    }

    /// How the meditator feels now, beside how they felt before when they said.
    private var mood: some View {
        VStack(spacing: 8) {
            Text("How do you feel now?")
                .font(.headline)
            MoodScale(selection: summary.moodAfter, onSelect: onRate)
            if let before = summary.moodBefore {
                Text("Before: \(before.title.lowercased())")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 32)
        .padding(.top, 8)
    }

    private var details: String {
        var parts = [summary.mode.title, duration]
        if summary.extraMinutes * 60 >= 1 {
            parts.append("\(Format.sitLength(seconds: summary.extraMinutes * 60)) extra")
        }
        if let breaths = summary.breaths {
            parts.append(Format.count(breaths, "breath"))
        }
        return parts.joined(separator: " · ")
    }

    private var duration: String {
        Format.sitLength(seconds: summary.minutes * 60)
    }

    private var returnsLine: String {
        switch summary.returns {
        case 0: "No returns marked. Noticing is the practice, so tap whenever you catch a drift."
        case 1: "You came back once. That moment of noticing is the practice."
        default: "You came back \(Format.number(summary.returns)) times. Each one is the practice."
        }
    }
}

#Preview {
    SummaryView(summary: SitSummary(mode: .cyclicSigh, minutes: 9, extraMinutes: 4, breaths: 30, returns: 7, completed: true,
                                    pauses: [SitPause(offset: 90, seconds: 140, cause: .interruption)],
                                    asksMood: true, moodBefore: .slightlyUnpleasant),
                onRate: { _ in }, onUndo: {}, onDone: {})
}
