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
    /// On from the start: one tap either side of a sit is what the stats' "How you felt" is made of,
    /// and without it the change a sit makes is never seen. Skipping is always one tap.
    static let ratingsDefault = true

    /// Ratings from a later version, or out of range, read as nothing rated.
    init?(stored: Int?) {
        guard let stored, let mood = Mood(rawValue: stored) else { return nil }
        self = mood
    }

    var title: String {
        switch self {
        case .veryUnpleasant: "Very unpleasant"
        case .unpleasant: "Unpleasant"
        case .slightlyUnpleasant: "Slightly unpleasant"
        case .neutral: "Neutral"
        case .slightlyPleasant: "Slightly pleasant"
        case .pleasant: "Pleasant"
        case .veryPleasant: "Very pleasant"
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
