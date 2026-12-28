import Foundation

/// The meditator's own line for the sit screen, in place of the one Natural breath or Open awareness
/// shows for most of the sit. Kept per practice; empty, the app's own words show.
enum SitWords {
    /// `@AppStorage` key for a practice's line.
    static func storageKey(_ mode: SessionMode) -> String { "sitWords.\(mode.rawValue)" }
    /// Short enough to take in at a glance, in two lines or so.
    static let limit = 60

    /// The sit screen's words with no paced breath, also once a guided start has ended.
    static var breatheNaturally: String {
        String(localized: "breathe naturally", comment: "The sit screen: the words under the breath ring, with no paced breath. Also the placeholder where the meditator can write their own instead, in Natural breath's settings")
    }

    /// The app's line that the meditator's own replaces; nil for the practices whose words change as
    /// they go, saying what to do now.
    static func standard(_ mode: SessionMode) -> String? {
        switch mode {
        case .natural: breatheNaturally
        case .openAwareness: mode.focusPrompts.first
        case .cyclicSigh, .box, .bodyScan, .lovingKindness: nil
        }
    }

    /// The practice's own line as a sit shows it, or nil when there's none.
    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> String? {
        guard standard(mode) != nil, let text = defaults.string(forKey: storageKey(mode)).map(Why.clean), !text.isEmpty else { return nil }
        return text
    }
}
