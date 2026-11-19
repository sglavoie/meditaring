import Foundation

/// How a meditator feels, rated with one tap before and after a sit. The seven steps are the
/// ones Apple Health uses for State of Mind, so a rating saved there reads the same as in the app.
enum Mood: Int, CaseIterable, Identifiable, Sendable {
    case veryUnpleasant = -3
    case unpleasant = -2
    case slightlyUnpleasant = -1
    case neutral = 0
    case slightlyPleasant = 1
    case pleasant = 2
    case veryPleasant = 3

    var id: Int { rawValue }

    /// `@AppStorage` key for asking how the meditator feels before and after each sit.
    static let ratingsKey = "moodRatings"
    /// Off until turned on. Asked after every sit, the rating teaches that a sit should leave
    /// you feeling better, when the practice is to let whatever is there be there; a before and
    /// after also mixes in expectation and the pull back to the middle. Anyone who wants to
    /// watch it can turn it on in Fine-tuning.
    static let ratingsDefault = false

    /// Ratings from a later version, or out of range, read as nothing rated.
    init?(stored: Int?) {
        guard let stored, let mood = Mood(rawValue: stored) else { return nil }
        self = mood
    }

    var title: String {
        switch self {
        case .veryUnpleasant: String(localized: "Very unpleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .unpleasant: String(localized: "Unpleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .slightlyUnpleasant: String(localized: "Slightly unpleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .neutral: String(localized: "Neutral", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .slightlyPleasant: String(localized: "Slightly pleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .pleasant: String(localized: "Pleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        case .veryPleasant: String(localized: "Very pleasant", comment: "How the meditator felt, on a seven-step scale (mood check-in, Last sit, Explore)")
        }
    }

    /// The mood as it reads mid-sentence, "Before: slightly pleasant".
    var titleInSentence: String {
        switch self {
        case .veryUnpleasant: String(localized: "very unpleasant", comment: "How the meditator felt, named mid-sentence: 'Before: very unpleasant' (summary), 'From around very unpleasant to …' (stats)")
        case .unpleasant: String(localized: "unpleasant", comment: "How the meditator felt, named mid-sentence: 'Before: unpleasant' (summary), 'From around unpleasant to …' (stats)")
        case .slightlyUnpleasant: String(localized: "slightly unpleasant", comment: "How the meditator felt, named mid-sentence: 'Before: slightly unpleasant' (summary), 'From around slightly unpleasant to …' (stats)")
        case .neutral: String(localized: "neutral", comment: "How the meditator felt, named mid-sentence: 'Before: neutral' (summary), 'From around neutral to …' (stats)")
        case .slightlyPleasant: String(localized: "slightly pleasant", comment: "How the meditator felt, named mid-sentence: 'Before: slightly pleasant' (summary), 'From around slightly pleasant to …' (stats)")
        case .pleasant: String(localized: "pleasant", comment: "How the meditator felt, named mid-sentence: 'Before: pleasant' (summary), 'From around pleasant to …' (stats)")
        case .veryPleasant: String(localized: "very pleasant", comment: "How the meditator felt, named mid-sentence: 'Before: very pleasant' (summary), 'From around very pleasant to …' (stats)")
        }
    }

    /// Health's valence, -1 to 1. Each step lands in the middle of Health's band for it.
    var valence: Double { Double(rawValue) / 3 }

    /// The step nearest an average rating, to name it in words.
    static func nearest(_ value: Double) -> Mood {
        Mood(rawValue: Int(value.rounded()).clamped(to: -3...3)) ?? .neutral
    }

    /// A change between ratings, in steps: "+1.5 steps", "−0.3 steps", "no change".
    static func change(_ steps: Double) -> String {
        let rounded = (steps * 10).rounded() / 10
        guard rounded != 0 else { return String(localized: "no change", comment: "Stats: an average mood change that rounds to zero steps") }
        let number = abs(rounded).formatted(.number.precision(.fractionLength(0...1)))
        let one = abs(rounded) == 1
        return switch (rounded > 0, one) {
        case (true, true): String(localized: "+\(number) step", comment: "Stats: an average mood change of one step up, as in '+1 step'")
        case (true, false): String(localized: "+\(number) steps", comment: "Stats: an average mood change up, with a decimal: '+1.5 steps'")
        case (false, true): String(localized: "−\(number) step", comment: "Stats: an average mood change of one step down, as in '−1 step'")
        case (false, false): String(localized: "−\(number) steps", comment: "Stats: an average mood change down, with a decimal: '−0.3 steps'")
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
