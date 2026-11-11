import Foundation

/// The one thing a summary shows beside its ring, if anything. The minute after a sit is the
/// quietest screen in the app, so the ring, its name and its returns are all it always shows; one
/// more thing may join them, the one that matters most, and the rest wait in Last sit and Explore.
enum SummaryAside: Equatable {
    /// What ended the sit, or why no ring grew: said first, since the ring can't say it.
    case ending(String)
    /// A milestone reached, which left a knot in the wood.
    case milestone(String)
    /// How the meditator feels now, when ratings are on.
    case mood
    /// A quiet word about the sit: its pauses, or how to mark a return.
    case note(String)
}

extension SitSummary {
    /// What ended the sit, then whether a ring grew, before anything else.
    var endingNote: String? {
        if endedAtOpenLimit {
            return String(localized: "Sat \(Int(SessionPlan.openEndedLimit / 3600)) hours, so the bell rang and the sit ended on its own and was kept.",
                          comment: "Summary, after an open-ended sit reached its limit of some hours (more than one)")
        }
        if endedAtOvertimeLimit {
            return String(localized: "Sat \(Int(SessionPlan.overtimeLimit / 60)) minutes past the bell, so the sit ended on its own and was kept.",
                          comment: "Summary, after a sit went on past its bell to the limit of some minutes (more than one)")
        }
        if endedWhilePaused {
            return saved ? String(localized: "Paused for 30 minutes, so the sit ended on its own and was kept.", comment: "Summary, after a sit left paused for 30 minutes")
                         : String(localized: "Paused for 30 minutes, so the sit ended on its own, too short to keep.", comment: "Summary, after a sit left paused for 30 minutes, too short to grow a ring")
        }
        if !saved { return String(localized: "Too short to keep, so no ring grew.", comment: "Summary, after a sit too short to keep") }
        return nil
    }

    /// What happened during the sit, then a word for next time. A paced sit needs no word about
    /// letting the breath go: its cues already let go of it before the bell.
    var quietNote: String? {
        if let pauses = Format.pauses(pauses) { return pauses }
        if returns == 0 { return String(localized: "Next time, a tap marks each drift you notice.", comment: "Summary, after a sit with no returns marked") }
        return nil
    }

    /// The one thing beside the ring: what ended the sit, then how the meditator feels, then a
    /// milestone, then a quiet note. `milestone` is what the new ring's knots say, if it has any.
    /// The rating comes before a milestone because the check-in promised to ask again; the
    /// milestone's knot stays in the wood, and Explore names it.
    func aside(milestone: String?) -> SummaryAside? {
        if let endingNote { return .ending(endingNote) }
        if asksMood { return .mood }
        if let milestone { return .milestone(milestone) }
        if let quietNote { return .note(quietNote) }
        return nil
    }
}
