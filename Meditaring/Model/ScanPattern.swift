import Foundation

/// How Body scan moves through the body: up once, from the feet (the app's own, as MBSR teaches it),
/// down once, from the head (the order U Ba Khin and S. N. Goenka teach), or in sweeps, head to
/// feet and back again, until the whole body rests before the bell.
enum ScanPattern: String, CaseIterable, Identifiable, Sendable {
    case up, down, sweeps

    static let `default` = ScanPattern.up
    static let storageKey = "bodyScanPattern"

    static func saved(defaults: UserDefaults = .standard) -> ScanPattern {
        defaults.string(forKey: storageKey).flatMap(ScanPattern.init(rawValue:)) ?? .default
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .up: String(localized: "Up", comment: "Practice settings, Body scan, Pattern: attention moves once from the feet to the head")
        case .down: String(localized: "Down", comment: "Practice settings, Body scan, Pattern: attention moves once from the head to the feet")
        case .sweeps: String(localized: "Sweeps", comment: "Practice settings, Body scan, Pattern: attention sweeps head to feet and back again, over and over")
        }
    }

    var detail: String {
        switch self {
        case .up: String(localized: "Once, from the feet to the head, then the whole body.", comment: "Practice settings, Body scan, Pattern: under 'Up'")
        case .down: String(localized: "Once, from the head to the feet, then the whole body.", comment: "Practice settings, Body scan, Pattern: under 'Down'")
        case .sweeps: String(localized: "Head to feet and back, again and again, then the whole body.", comment: "Practice settings, Body scan, Pattern: under 'Sweeps'")
        }
    }
}

/// How long one sweep of Body scan takes, one way, head to feet or feet to head, in whole minutes.
enum SweepMinutes {
    static let storageKey = "bodyScanSweepMinutes"
    static let range = 1...10
    static let standard = 3

    static func clamped(_ minutes: Int) -> Int { min(range.upperBound, max(range.lowerBound, minutes)) }

    static func saved(defaults: UserDefaults = .standard) -> Int {
        clamped(defaults.object(forKey: storageKey) as? Int ?? standard)
    }
}

/// Ending a sit with good wishes for all beings, as Vipassana courses end each sit with mettā: the
/// last minutes before the bell turn from the practice to the wish, at a soft bell and, unless asked
/// not to, a quiet voice saying it. Off unless turned on, and only for the practices with no other
/// wishes in them, Natural breath and Body scan. An open-ended sit has no end to count back from,
/// so it never closes this way. Persisted per practice as "on,minutes,speaks": "1,2,1".
struct MettaClose: Sendable, Equatable, RawRepresentable {
    static func storageKey(_ mode: SessionMode) -> String { "mettaClose.\(mode.rawValue)" }
    static let minutesRange = 1...3

    var isOn = false
    var minutes = 2
    /// Whether the voice says the wish as the close begins, after its bell.
    var speaks = true

    init() {}

    init(isOn: Bool, minutes: Int, speaks: Bool = true) {
        self.isOn = isOn
        self.minutes = min(Self.minutesRange.upperBound, max(Self.minutesRange.lowerBound, minutes))
        self.speaks = speaks
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 3, (0...1).contains(parts[0]), Self.minutesRange.contains(parts[1]),
              (0...1).contains(parts[2]) else { return nil }
        self.init(isOn: parts[0] == 1, minutes: parts[1], speaks: parts[2] == 1)
    }

    var rawValue: String { "\(isOn ? 1 : 0),\(minutes),\(speaks ? 1 : 0)" }

    /// The practice's close as it's saved; always off for a practice that doesn't offer one.
    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> MettaClose {
        guard mode.offersMettaClose else { return MettaClose() }
        return defaults.string(forKey: storageKey(mode)).flatMap(MettaClose.init(rawValue:)) ?? MettaClose()
    }

    /// What the voice says as the close begins, in the app's language.
    static var wish: String {
        String(localized: "may all beings be well", comment: "Said by the voice as a sit's closing good wishes begin, in Natural breath and Body scan: as recorded (Design/Voice/lines), and as quoted in settings; lower case, like the other spoken lines")
    }

    /// How long after the close's bell the wish is said: long enough for the bell to bloom first.
    static let wishDelay = 1.5

    /// The recorded clip for `wish`, a line in `Design/Voice/lines` like the focuses.
    static let clipName = "may-all-beings-be-well"

    /// The bell that opens the close: Loving-kindness's for all beings, the highest of its circle.
    static let bell = (index: 4, of: 5)
}

extension SessionMode {
    /// Whether the practice can end with a few minutes of good wishes for all beings. Not the paced
    /// breaths, which hand the breath back before the bell instead, nor Loving-kindness, which is
    /// all wishes already, nor Open awareness, which has no anchor to turn from.
    var offersMettaClose: Bool {
        switch self {
        case .natural, .bodyScan: true
        case .cyclicSigh, .box, .lovingKindness, .openAwareness: false
        }
    }
}
