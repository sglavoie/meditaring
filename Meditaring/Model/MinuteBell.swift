import Foundation

/// The sound that marks each whole minute, chosen per practice. Each is synthesized once, when
/// the sit begins, into a short recording the sit then plays at every minute.
enum MinuteBell: String, CaseIterable, Identifiable, Sendable {
    case softBell, chime, tingsha, templeBell, gong, bowl

    /// What a practice uses until another is chosen: the bell every minute rang before there was a choice.
    static let standard = MinuteBell.softBell

    static func storageKey(_ mode: SessionMode) -> String { "minuteBellSound.\(mode.rawValue)" }

    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> MinuteBell {
        defaults.string(forKey: storageKey(mode)).flatMap(MinuteBell.init(rawValue:)) ?? standard
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .softBell: "Soft bell"
        case .chime: "Chime"
        case .tingsha: "Tingsha"
        case .templeBell: "Temple bell"
        case .gong: "Gong"
        case .bowl: "Singing bowl"
        }
    }

    /// The bell's name as it reads mid-sentence, "soft bell each minute".
    var titleInSentence: String {
        switch self {
        case .softBell: String(localized: "soft bell", comment: "The Soft bell minute bell, named mid-sentence in the line above a practice's lengths: 'soft bell each minute'")
        case .chime: String(localized: "chime", comment: "The Chime minute bell, named mid-sentence in the line above a practice's lengths: 'chime each minute'")
        case .tingsha: String(localized: "tingsha", comment: "The Tingsha minute bell, named mid-sentence in the line above a practice's lengths: 'tingsha each minute'")
        case .templeBell: String(localized: "temple bell", comment: "The Temple bell minute bell, named mid-sentence in the line above a practice's lengths: 'temple bell each minute'")
        case .gong: String(localized: "gong", comment: "The Gong minute bell, named mid-sentence in the line above a practice's lengths: 'gong each minute'")
        case .bowl: String(localized: "singing bowl", comment: "A singing bowl, named mid-sentence in the line above a practice's lengths, as the background sound ('singing bowl for 5 min') or the minute bell ('singing bowl each minute')")
        }
    }

    var detail: String {
        switch self {
        case .softBell: "Low and gentle, gone in a few seconds."
        case .chime: "A single metal chime, bright and clear."
        case .tingsha: "Two small cymbals touched together: high, with a shimmer."
        case .templeBell: "A deep bronze bell with a long, humming tail."
        case .gong: "A low gong struck softly, its shimmer swelling after the strike."
        case .bowl: "A small bowl struck once, wavering as it rings."
        }
    }
}
