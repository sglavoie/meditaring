import Foundation

/// How a sit is paced. Each mode grows its own tree, and every sit also grows the global one.
enum SessionMode: String, CaseIterable, Identifiable, Sendable, Codable {
    /// No pattern: only the session length is set. The default.
    case natural
    /// Two inhales and one long exhale, cued by sound and haptics.
    case cyclicSigh
    /// Attention moves up through the body, from the feet to the crown, at a soft cue.
    case bodyScan
    /// Good wishes offered to a widening circle: yourself, someone you love, someone neutral,
    /// someone difficult, then everyone.
    case lovingKindness
    /// No anchor at all: resting in awareness of whatever arises. One bell opens it.
    case openAwareness
    /// In, hold, out, hold, each for a count the meditator sets.
    case box

    static let `default` = SessionMode.natural

    var id: String { rawValue }

    var title: String {
        switch self {
        case .natural: "Natural breath"
        case .cyclicSigh: "Cyclic sigh"
        case .box: "Box breathing"
        case .bodyScan: "Body scan"
        case .lovingKindness: "Loving-kindness"
        case .openAwareness: "Open awareness"
        }
    }

    var symbol: String {
        switch self {
        case .natural: "wind"
        case .cyclicSigh: "arrow.up.arrow.down"
        case .box: "arrow.clockwise.square"
        case .bodyScan: "figure.stand"
        case .lovingKindness: "heart"
        case .openAwareness: "circle.dashed"
        }
    }

    /// The settings worth telling sits apart by, as stored on a `Sit`. Nil for modes without any.
    func timing(box: BoxTiming = BoxTiming(), sigh: SighTiming = SighTiming()) -> String? {
        switch self {
        case .natural, .bodyScan, .lovingKindness, .openAwareness: nil
        case .cyclicSigh: sigh.rawValue
        case .box: box.rawValue
        }
    }

    /// A sit's stored timing, filled in for sits saved before the mode's timing could change:
    /// every cyclic sigh then was 3 in, 6 out. Nil when the mode has no timing.
    func storedTiming(_ timing: String) -> String? {
        if !timing.isEmpty { return timing }
        return self == .cyclicSigh ? SighTiming().rawValue : nil
    }

    /// How a stored timing reads on screen, e.g. "4 · 4 · 4 · 4 s" or "3 + 1 in · 6 out s".
    func timingLabel(_ timing: String) -> String? {
        switch self {
        case .natural, .bodyScan, .lovingKindness, .openAwareness: nil
        case .cyclicSigh: SighTiming(rawValue: timing).map { "\($0.inhale) + \(SighTiming.topUp) in · \($0.exhale) out s" }
        case .box: BoxTiming(rawValue: timing).map { "\($0.inhale) · \($0.holdIn) · \($0.exhale) · \($0.holdOut) s" }
        }
    }

    /// The paced breath, or nil when the meditator breathes however they like.
    /// `box` and `sigh` are the meditator's own timings for those modes.
    func pattern(box: BoxTiming = BoxTiming(), sigh: SighTiming = SighTiming()) -> BreathPattern? {
        switch self {
        case .natural, .bodyScan, .lovingKindness, .openAwareness: nil
        case .cyclicSigh: .cyclicSigh(sigh)
        case .box: .box(box)
        }
    }

    /// Whether the practice rests on the breath. The others never mention it, even after the bell.
    var isBreathPractice: Bool {
        switch self {
        case .natural, .cyclicSigh, .box: true
        case .bodyScan, .lovingKindness, .openAwareness: false
        }
    }

    /// What attention rests on, in order, as the sit screen words it. The sit is shared equally
    /// between them, and a soft cue marks the start of each. Empty for the breath practices.
    var focuses: [String] {
        switch self {
        case .natural, .cyclicSigh, .box: []
        case .bodyScan: ["the feet", "the lower legs", "the knees and thighs", "the hips and pelvis",
                         "the belly and lower back", "the chest and upper back", "the hands and arms",
                         "the shoulders and neck", "the face and head", "the whole body"]
        case .lovingKindness: ["yourself", "someone you love", "someone you barely know",
                               "someone difficult", "all beings"]
        case .openAwareness: ["whatever arises"]
        }
    }

    /// The recorded clip for each spoken focus, by file name without extension: "lower-legs".
    /// Each is a line in `Design/Voice/lines.txt`, which is what gets recorded.
    var focusClipNames: [String] { spokenFocuses.map(Self.clipName) }

    static func clipName(_ words: String) -> String {
        words.lowercased().replacingOccurrences(of: " ", with: "-")
    }

    /// The few words a quiet voice can say once, halfway through, inviting the meditator to let
    /// whatever is there be there. Only for the practices with no cues after they begin; nil for the rest.
    var allowingReminder: String? {
        switch self {
        case .natural, .openAwareness: "let it be"
        case .cyclicSigh, .box, .bodyScan, .lovingKindness: nil
        }
    }

    /// The recorded clip for `allowingReminder`, a line in `Design/Voice/lines.txt` like the focuses.
    var allowingReminderClipName: String? { allowingReminder.map(Self.clipName) }

    /// What the voice says as each focus begins: just its name, as plainly as it can be said.
    var spokenFocuses: [String] {
        switch self {
        case .openAwareness: ["open awareness"]
        default: focuses.map { $0.hasPrefix("the ") ? String($0.dropFirst(4)) : $0 }
        }
    }
}
