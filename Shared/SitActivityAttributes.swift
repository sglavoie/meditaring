// Live Activities don't exist on the Mac, where ActivityKit is unavailable.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import Foundation

/// A sit on the Lock Screen and in the Dynamic Island: how long until the bell, quietly, for
/// the times the phone does get glanced at.
struct SitActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        enum Phase: String, Codable, Hashable {
            case sitting, paused, overtime
        }

        var phase: Phase
        /// When the sit's time began, moved on by any pauses, so `bellAt` minus it is the length.
        var startedAt: Date
        /// When the bell rings, or rang, past the bell.
        var bellAt: Date
        /// Seconds left before the bell, held still while paused. For an open-ended sit, seconds sat.
        var remaining: Double
        /// Whether the sit has no bell, so its time counts up from `startedAt` with nothing to fill.
        var openEnded = false
    }

    var practice: String
    /// An SF Symbol name for the practice.
    var symbol: String
}
#endif
