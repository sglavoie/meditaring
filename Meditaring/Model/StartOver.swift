import Foundation
import SwiftData

/// Clears the meditator's history so practice can begin again from nothing, as after trying the
/// app out. Every sit goes, on every phone signed in to the same iCloud, and with it the starting
/// plan and the introduction, which then opens again. Settings stay: they're how the app is set
/// up, not what was sat. The lines on why they sit go only when asked, since they're their own words.
enum StartOver {
    /// `UserDefaults` keys that follow what was sat rather than how the app is set up.
    static let progressKeys = [
        StartingPlan.startedKey,
        StartingPlan.introSeenKey,
        Why.lastShownKey,
    ]

    /// Deletes every sit, and every reason when `reasons` is set, and forgets the progress kept
    /// on this phone. The caller takes the sits out of Health.
    static func erase(reasons: Bool, context: ModelContext, defaults: UserDefaults = .standard) throws {
        // One by one rather than as a batch: a batch delete skips the context, so iCloud never hears of it.
        try context.fetch(FetchDescriptor<Sit>()).forEach(context.delete)
        if reasons { try context.fetch(FetchDescriptor<WhyEntry>()).forEach(context.delete) }
        try context.save()
        progressKeys.forEach(defaults.removeObject(forKey:))
    }
}
