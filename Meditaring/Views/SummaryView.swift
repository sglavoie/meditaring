import SwiftUI

struct SummaryView: View {
    let summary: SitSummary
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
            Spacer()
            Button("Done", action: onDone)
                .buttonStyle(.bordered)
                .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }

    private var details: String {
        var parts = [summary.mode.title, duration]
        if let breaths = summary.breaths {
            parts.append(Format.count(breaths, "breath"))
        }
        return parts.joined(separator: " · ")
    }

    private var duration: String {
        summary.minutes < 1
            ? "\(Int((summary.minutes * 60).rounded())) sec"
            : Format.practiceTime(minutes: summary.minutes)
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
    SummaryView(summary: SitSummary(mode: .cyclicSigh, minutes: 5, breaths: 30, returns: 7, completed: true)) {}
}
