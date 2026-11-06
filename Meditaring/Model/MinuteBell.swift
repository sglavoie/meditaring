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
