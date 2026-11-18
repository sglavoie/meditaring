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
        case .natural: String(localized: "Natural breath", comment: "A practice's name, as a title: picker, page title, Last sit")
        case .cyclicSigh: String(localized: "Cyclic sigh", comment: "A practice's name, as a title: picker, page title, Last sit")
        case .box: String(localized: "Box breathing", comment: "A practice's name, as a title: picker, page title, Last sit")
        case .bodyScan: String(localized: "Body scan", comment: "A practice's name, as a title: picker, page title, Last sit")
        case .lovingKindness: String(localized: "Loving-kindness", comment: "A practice's name, as a title: picker, page title, Last sit")
        case .openAwareness: String(localized: "Open awareness", comment: "A practice's name, as a title: picker, page title, Last sit")
        }
    }

    /// The practice's name as it reads mid-sentence, "your 10th sit of body scan": its own entry,
    /// since letter case is the language's to decide, not the code's.
    var titleInSentence: String {
        switch self {
        case .natural: String(localized: "natural breath", comment: "The Natural breath practice, named mid-sentence: 'Your 10th sit of natural breath'")
        case .cyclicSigh: String(localized: "cyclic sigh", comment: "The Cyclic sigh practice, named mid-sentence: 'Your 10th sit of cyclic sigh'")
        case .box: String(localized: "box breathing", comment: "The Box breathing practice, named mid-sentence: 'Your 10th sit of box breathing'")
        case .bodyScan: String(localized: "body scan", comment: "The Body scan practice, named mid-sentence: 'Your 10th sit of body scan'")
        case .lovingKindness: String(localized: "loving-kindness", comment: "The Loving-kindness practice, named mid-sentence: 'Your 10th sit of loving-kindness'")
        case .openAwareness: String(localized: "open awareness", comment: "The Open awareness practice, named mid-sentence: 'Your 10th sit of open awareness'")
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
        case .cyclicSigh: SighTiming(rawValue: timing).map { String(localized: "\($0.inhale) + \(SighTiming.topUp) in · \($0.exhale) out s", comment: "A paced practice's counts in seconds, as Last sit and Explore show them: a cyclic sigh, its breath in, the top-up sip and its breath out, '3 + 1 in · 6 out s'") }
        case .box: BoxTiming(rawValue: timing).map { String(localized: "\($0.inhale) · \($0.holdIn) · \($0.exhale) · \($0.holdOut) s", comment: "A paced practice's counts in seconds, as Last sit and Explore show them: box breathing, in, hold, out, hold, '4 · 4 · 4 · 4 s'") }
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

    /// Whether the practice can count its breaths, one to ten, in its settings: only Natural breath,
    /// the one with nothing else to follow.
    var countsBreaths: Bool { self == .natural }

    /// Whether the practice rests on the breath. The others never mention it, even after the bell.
    var isBreathPractice: Bool {
        switch self {
        case .natural, .cyclicSigh, .box: true
        case .bodyScan, .lovingKindness, .openAwareness: false
        }
    }

    /// What attention rests on, in order, in English. The sit is shared equally between them, and
    /// a soft cue marks the start of each. Empty for the breath practices. These words name the voice's
    /// clips, so they stay English here; the voice says `spokenFocuses`, the sit screen shows
    /// `focusPrompts`, and the guide `listedFocuses`.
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

    /// The focuses as the sit screen words them, one for each of `focuses`, in order: "feel the feet".
    var focusPrompts: [String] {
        switch self {
        case .natural, .cyclicSigh, .box: []
        case .bodyScan: [
            String(localized: "feel the feet", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 1 of 10"),
            String(localized: "feel the lower legs", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 2 of 10"),
            String(localized: "feel the knees and thighs", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 3 of 10"),
            String(localized: "feel the hips and pelvis", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 4 of 10"),
            String(localized: "feel the belly and lower back", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 5 of 10"),
            String(localized: "feel the chest and upper back", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 6 of 10"),
            String(localized: "feel the hands and arms", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 7 of 10"),
            String(localized: "feel the shoulders and neck", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 8 of 10"),
            String(localized: "feel the face and head", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 9 of 10"),
            String(localized: "feel the whole body", comment: "Sit screen, under the breath ring: where attention rests now, Body scan, part 10 of 10"),
        ]
        case .lovingKindness: [
            String(localized: "wish yourself well", comment: "Sit screen, under the breath ring: where attention rests now, Loving-kindness, person 1 of 5"),
            String(localized: "wish someone you love well", comment: "Sit screen, under the breath ring: where attention rests now, Loving-kindness, person 2 of 5"),
            String(localized: "wish someone you barely know well", comment: "Sit screen, under the breath ring: where attention rests now, Loving-kindness, person 3 of 5"),
            String(localized: "wish someone difficult well", comment: "Sit screen, under the breath ring: where attention rests now, Loving-kindness, person 4 of 5"),
            String(localized: "wish all beings well", comment: "Sit screen, under the breath ring: where attention rests now, Loving-kindness, person 5 of 5"),
        ]
        case .openAwareness: [String(localized: "rest with whatever arises", comment: "Sit screen, under the breath ring: where attention rests now, Open awareness, its one focus")]
        }
    }

    /// The focuses as the guide lists them, each starting a line: "The feet".
    var listedFocuses: [String] {
        switch self {
        case .natural, .cyclicSigh, .box: []
        case .bodyScan: [
            String(localized: "The feet", comment: "Guide, Body scan, 'The parts, in order': 1st part"),
            String(localized: "The lower legs", comment: "Guide, Body scan, 'The parts, in order': 2nd part"),
            String(localized: "The knees and thighs", comment: "Guide, Body scan, 'The parts, in order': 3rd part"),
            String(localized: "The hips and pelvis", comment: "Guide, Body scan, 'The parts, in order': 4th part"),
            String(localized: "The belly and lower back", comment: "Guide, Body scan, 'The parts, in order': 5th part"),
            String(localized: "The chest and upper back", comment: "Guide, Body scan, 'The parts, in order': 6th part"),
            String(localized: "The hands and arms", comment: "Guide, Body scan, 'The parts, in order': 7th part"),
            String(localized: "The shoulders and neck", comment: "Guide, Body scan, 'The parts, in order': 8th part"),
            String(localized: "The face and head", comment: "Guide, Body scan, 'The parts, in order': 9th part"),
            String(localized: "The whole body", comment: "Guide, Body scan, 'The parts, in order': last, resting with the whole body"),
        ]
        case .lovingKindness: [
            String(localized: "Yourself", comment: "Guide, Loving-kindness, 'The circle, in order': 1st person, the meditator"),
            String(localized: "Someone you love", comment: "Guide, Loving-kindness, 'The circle, in order': 2nd person"),
            String(localized: "Someone you barely know", comment: "Guide, Loving-kindness, 'The circle, in order': 3rd person"),
            String(localized: "Someone difficult", comment: "Guide, Loving-kindness, 'The circle, in order': 4th person"),
            String(localized: "All beings", comment: "Guide, Loving-kindness, 'The circle, in order': last, everyone"),
        ]
        case .openAwareness: [String(localized: "Whatever arises", comment: "Guide, Open awareness: the one focus")]
        }
    }

    /// The recorded clip for each spoken focus, by file name without extension: "lower-legs".
    /// These are stable IDs, made from the English words whatever the app's language: each is a
    /// line in every `Design/Voice/lines/<lang>.txt`, which holds what that language says for it.
    var focusClipNames: [String] { englishSpokenFocuses.map(Self.clipName) }

    static func clipName(_ words: String) -> String {
        words.lowercased().replacingOccurrences(of: " ", with: "-")
    }

    /// The spoken focuses in English, which name the clips.
    private var englishSpokenFocuses: [String] {
        switch self {
        case .openAwareness: ["open awareness"]
        default: focuses.map { $0.hasPrefix("the ") ? String($0.dropFirst(4)) : $0 }
        }
    }

    /// The few words a quiet voice can say once, halfway through, inviting the meditator to let
    /// whatever is there be there, in the app's language. Only for the practices with no cues
    /// after they begin; nil for the rest.
    var allowingReminder: String? {
        switch self {
        case .natural, .openAwareness: String(localized: "let it be", comment: "Said by the voice once, halfway through a sit of Natural breath or Open awareness: let whatever is there be there. The same words as the line recorded for it (Design/Voice/lines) and as those quoted in settings")
        case .cyclicSigh, .box, .bodyScan, .lovingKindness: nil
        }
    }

    /// The recorded clip for `allowingReminder`, a line in `Design/Voice/lines` like the focuses.
    var allowingReminderClipName: String? { allowingReminder == nil ? nil : "let-it-be" }

    /// What the voice says as each focus begins, in the app's language: just its name, as plainly
    /// as it can be said. The synthesized voice reads these; a recording says the same words.
    var spokenFocuses: [String] {
        switch self {
        case .natural, .cyclicSigh, .box: []
        case .bodyScan: [
            String(localized: "feet", comment: "Said by the voice as Body scan's part 1 of 10 begins: just its name. The same words as the line recorded for it (Design/Voice/lines) and as those quoted in settings"),
            String(localized: "lower legs", comment: "Said by the voice as Body scan's part 2 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "knees and thighs", comment: "Said by the voice as Body scan's part 3 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "hips and pelvis", comment: "Said by the voice as Body scan's part 4 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "belly and lower back", comment: "Said by the voice as Body scan's part 5 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "chest and upper back", comment: "Said by the voice as Body scan's part 6 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "hands and arms", comment: "Said by the voice as Body scan's part 7 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "shoulders and neck", comment: "Said by the voice as Body scan's part 8 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "face and head", comment: "Said by the voice as Body scan's part 9 of 10 begins: just its name, as recorded (Design/Voice/lines)"),
            String(localized: "whole body", comment: "Said by the voice as Body scan's last part begins, resting with the whole body: just its name, as recorded (Design/Voice/lines)"),
        ]
        case .lovingKindness: [
            String(localized: "yourself", comment: "Said by the voice as Loving-kindness's person 1 of 5 begins, the meditator: just the name. The same words as the line recorded for it (Design/Voice/lines) and as those quoted in settings"),
            String(localized: "someone you love", comment: "Said by the voice as Loving-kindness's person 2 of 5 begins: just the name, as recorded (Design/Voice/lines)"),
            String(localized: "someone you barely know", comment: "Said by the voice as Loving-kindness's person 3 of 5 begins: just the name, as recorded (Design/Voice/lines)"),
            String(localized: "someone difficult", comment: "Said by the voice as Loving-kindness's person 4 of 5 begins: just the name, as recorded (Design/Voice/lines)"),
            String(localized: "all beings", comment: "Said by the voice as Loving-kindness's last person begins, everyone: just the name, as recorded (Design/Voice/lines)"),
        ]
        // The practice's own name, said once as the sit begins; it shares that entry ("open awareness").
        case .openAwareness: [String(localized: "open awareness", comment: "The Open awareness practice, named mid-sentence: 'Your 10th sit of open awareness'")]
        }
    }
}
