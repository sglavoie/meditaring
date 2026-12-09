import SwiftData
import SwiftUI

struct SitSummary: Equatable {
    var mode: SessionMode
    /// The whole sit, extra time included.
    var minutes: Double
    /// The part of `minutes` sat after the bell.
    var extraMinutes: Double = 0
    /// Paced breaths taken; nil for an unpaced sit.
    var breaths: Int?
    var returns: Int
    var completed: Bool
    /// False when the sit was too short to keep, so it grew no ring.
    var saved = true
    var pauses: [SitPause] = []
    /// True when the sit ended on its own after a long pause.
    var endedWhilePaused = false
    /// True when the sit carried on past the bell until the overtime limit ended it.
    var endedAtOvertimeLimit = false
    /// True when an open-ended sit lasted until `SessionPlan.openEndedLimit` ended it.
    var endedAtOpenLimit = false
    /// Whether the summary asks how the meditator feels now.
    var asksMood = false
    var moodBefore: Mood?
    var moodAfter: Mood?
    /// Whether the sit was silent, so its summary makes no sound either.
    var silent = false
    /// The word carved into the new ring, if any.
    var note = ""
    /// Whether the sit ended after dark, so its summary comes up in lamplight rather than daylight.
    var night = false

    /// A short sit that was kept can be undone, in case it began by mistake.
    var canUndo: Bool { saved && minutes * 60 < Sit.undoSeconds }
}
