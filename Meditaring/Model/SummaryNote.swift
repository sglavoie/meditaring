import Foundation

extension SitSummary {
    /// The one quiet line under a summary's ring, if it has something to say. The minute after a
    /// sit is the quietest screen in the app, so it never stacks notes: the one that matters most
    /// is said, and the rest (pauses, time past the bell) wait in Last sit and Explore, with the
    /// ring's other details.
    ///
    /// What ended the sit comes first, then whether a ring grew, then what happened during it, then
    /// a word for next time.
    var marginNote: String? {
        if endedAtOpenLimit {
            return "Sat \(Int(SessionPlan.openEndedLimit / 3600)) hours, so the bell rang and the sit ended on its own and was kept."
        }
        if endedAtOvertimeLimit {
            return "Sat \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, so the sit ended on its own and was kept."
        }
        if endedWhilePaused {
            return saved ? "Paused for 30 minutes, so the sit ended on its own and was kept."
                         : "Paused for 30 minutes, so the sit ended on its own, too short to keep."
        }
        if !saved { return "Too short to keep, so no ring grew." }
        if let pauses = Format.pauses(pauses) { return pauses }
        if completed && mode.pattern() != nil && extraMinutes * 60 < 1 {
            return "Let your breath find its own pace again."
        }
        if returns == 0 { return "Next time, a tap marks each drift you notice." }
        return nil
    }
}
