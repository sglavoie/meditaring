import Foundation

/// How Body scan and Loving-kindness mark each move to the next part or person: a soft bell that
/// rises in pitch from the first to the last, or a voice naming who or what comes next. Either one,
/// chosen per practice. Bells unless the voice is chosen: they leave the words to the meditator, and
/// Body scan's can move through as many parts as the meditator likes.
enum FocusCue: String, CaseIterable, Identifiable, Sendable {
    case bells, voice

    static let `default` = FocusCue.bells

    /// `@AppStorage` key for a practice's cue, kept per practice.
    static func storageKey(_ mode: SessionMode) -> String { "focusCue.\(mode.rawValue)" }

    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> FocusCue {
        defaults.string(forKey: storageKey(mode)).flatMap(FocusCue.init(rawValue:)) ?? .default
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bells: String(localized: "Rising bells", comment: "Practice settings, Body scan and Loving-kindness, Cues: a soft bell marks each move, its pitch rising from the first to the last")
        case .voice: String(localized: "Voice", comment: "Practice settings, Body scan and Loving-kindness, Cues: a voice names each part or person as it begins")
        }
    }

    /// The choice's line under its title, in `mode`'s own terms.
    func detail(_ mode: SessionMode) -> String {
        switch (self, mode) {
        case (.bells, .bodyScan): String(localized: "A soft bell at each part, low at the feet and higher as you go. Choose how many parts.", comment: "Practice settings, Body scan, Cues: under 'Rising bells'")
        case (.bells, _): String(localized: "A soft bell for each person, low for yourself and higher as the circle widens.", comment: "Practice settings, Loving-kindness, Cues: under 'Rising bells'")
        case (.voice, .bodyScan): String(localized: "A quiet voice names each of the 10 parts, after a soft tone.", comment: "Practice settings, Body scan, Cues: under 'Voice'")
        case (.voice, _): String(localized: "A quiet voice names each person, after a soft tone.", comment: "Practice settings, Loving-kindness, Cues: under 'Voice'")
        }
    }
}

/// How many parts Body scan's rising bells move through: the meditator's own choice, each part
/// whatever they make it. The voice always names its own ten.
enum FocusParts {
    static let storageKey = "bodyScanParts"
    static let range = 2...10
    /// As many as the voice names, so switching between the two keeps the same scan.
    static let standard = 10

    static func clamped(_ parts: Int) -> Int { min(range.upperBound, max(range.lowerBound, parts)) }

    static func saved(defaults: UserDefaults = .standard) -> Int {
        clamped(defaults.object(forKey: storageKey) as? Int ?? standard)
    }
}

extension SessionMode {
    /// Whether the practice moves through several focuses, so each move is marked by a rising bell
    /// or named by the voice, as the meditator chooses.
    var hasSteps: Bool { focuses.count > 1 }

    /// Whether the meditator chooses how many parts the bells move through: only Body scan, whose
    /// parts can be grouped however suits the body. Loving-kindness keeps its circle of five.
    var choosesParts: Bool { self == .bodyScan }

    /// How many focuses a sit moves through when `cue` marks them and the meditator chose `parts`.
    func focusCount(cue: FocusCue, parts: Int) -> Int {
        choosesParts && cue == .bells ? FocusParts.clamped(parts) : focuses.count
    }

    /// Which of the practice's focuses a sit of `count` takes at each place, in order: each in turn,
    /// unless `falling`, when a body scan of its usual parts goes from the head down to the feet and
    /// still rests with the whole body last. A scan of the meditator's own number of parts has no
    /// names to reorder ("part 2 of 5" counts from wherever the scan starts), so it keeps its order.
    func focusOrder(count: Int, falling: Bool) -> [Int] {
        let order = Array(0..<count)
        guard falling, count == focuses.count, count > 1 else { return order }
        return order.dropLast().reversed() + [count - 1]
    }

    /// The sit screen's words for what attention rests on at `moment` in `plan`: in a sweeping scan,
    /// which way it sweeps, or the whole body; otherwise the focus at that place in the sit's order.
    func focusPrompt(_ moment: BreathMoment, in plan: SessionPlan) -> String {
        if plan.sweepSeconds != nil {
            switch moment.focus {
            case SessionPlan.sweepDown: return String(localized: "sweeping down", comment: "Sit screen, under the breath ring: Body scan in sweeps, while attention sweeps down from the head to the feet")
            case SessionPlan.sweepUp: return String(localized: "sweeping up", comment: "Sit screen, under the breath ring: Body scan in sweeps, while attention sweeps up from the feet to the head")
            default: return focusPrompts.last ?? ""
            }
        }
        let order = focusOrder(count: plan.focuses, falling: plan.focusesFall)
        guard order.indices.contains(moment.focus) else { return "" }
        return focusPrompt(order[moment.focus], of: plan.focuses)
    }

    /// The sit screen's words for focus `index` of `count`: the practice's own when the sit moves
    /// through its usual focuses, "part 3 of 5" when the meditator chose their own number of parts.
    func focusPrompt(_ index: Int, of count: Int) -> String {
        let prompts = focusPrompts
        if count == prompts.count { return prompts.indices.contains(index) ? prompts[index] : "" }
        guard index >= 0, index < count else { return "" }
        let number = index + 1
        return String(localized: "part \(number) of \(count)", comment: "Sit screen, under the breath ring: Body scan with rising bells and the meditator's own number of parts, the part attention rests on now, 'part 3 of 5'")
    }
}
