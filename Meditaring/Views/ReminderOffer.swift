import SwiftUI

/// The offer of a daily reminder, made once as a starting plan begins: a plan is kept by sitting on
/// most days, and a sit that follows something already done each day comes more easily than one
/// set by a bare alarm. One tap on a routine turns the reminder on at its usual time, linked to it;
/// its time, its days or a routine in the meditator's own words wait in Settings, under Reminder.
struct ReminderOffer: View {
    /// Called once the offer is taken or let go.
    let done: () -> Void
    @AppStorage(DailyReminder.enabledKey) private var remindsDaily = false
    @AppStorage(DailyReminder.minutesKey) private var reminderMinutes = DailyReminder.defaultMinutes
    @AppStorage(DailyReminder.anchorKey) private var reminderAnchor = ReminderAnchor.none
    @AppStorage(ReminderWeek.storageKey) private var reminderWeek = ReminderWeek()
    /// Set while the system asks to allow notifications, so a second tap can't ask again.
    @State private var asking = false

    /// The routines offered, in the order of a day. A routine of one's own needs writing, so it
    /// waits in Settings.
    static let routines: [ReminderAnchor] = [.wakingUp, .coffee, .lunch, .gettingHome, .bed]

    static var title: String {
        String(localized: "A moment each day", comment: "Intro and Settings, the offer of a daily reminder as the starting plan begins: its title")
    }

    /// What the offer says above its choices.
    @ViewBuilder static var lines: some View {
        Text("The plan moves on as you sit, and a sit comes most easily after something you already do each day. Pick that moment, and a gentle note will come then.")
    }

    var body: some View {
        VStack(spacing: 16) {
            FlowRow(spacing: 8) {
                ForEach(Self.routines) { routine in
                    Button { choose(routine) } label: {
                        Text("\(routine.title) · \(Self.time(routine))")
                    }
                    .buttonStyle(.woodQuietSmall)
                    .accessibilityLabel("\(routine.title), \(Self.time(routine))")
                }
            }
            Text("Change its time or days, or write your own routine, in Settings.")
                .font(.sans(.footnote))
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Not now", action: done)
        }
        .disabled(asking)
    }

    private static func time(_ routine: ReminderAnchor) -> String {
        DailyReminder.time(routine.usualMinutes ?? DailyReminder.defaultMinutes)
            .formatted(date: .omitted, time: .shortened)
    }

    /// Links the reminder to `routine` at its usual time, every day, then asks to send notifications.
    /// Turned down, the reminder stays off, and Settings says how to allow it later.
    private func choose(_ routine: ReminderAnchor) {
        guard let usual = routine.usualMinutes else { return }
        asking = true
        reminderAnchor = routine
        reminderMinutes = usual
        reminderWeek.perDay = false
        reminderWeek.setAll(minutes: usual)
        Task {
            remindsDaily = await Reminders.requestAccess()
            Reminders.reschedule()
            asking = false
            done()
        }
    }
}

/// The offer on a page of its own, for a plan started from Settings.
struct ReminderOfferSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        IntroPage(symbol: "bell", title: ReminderOffer.title) {
            ReminderOffer.lines
        } footer: {
            ReminderOffer { dismiss() }
        }
        .padding(.top, 24)
        .background(Palette.background.ignoresSafeArea())
    }
}

/// Lays its views out in rows, as words wrap, each row centred.
private struct FlowRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(width: bounds.width, subviews: subviews) {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                                      proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? min(size.width, width) : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

#Preview {
    ReminderOfferSheet()
}
