import Foundation

/// How long a paced sit guides the breath before handing it back: the whole sit, as it always has,
/// or only its first few minutes, after which the cue fades away and the rest of the sit is unpaced,
/// to the bell. Only the cyclic sigh and box breathing have one. Kept per practice, with the last
/// custom length, as "choice,custom": "3,10", "custom,8".
struct GuidedStart: Sendable, Equatable, RawRepresentable {
    enum Choice: String, CaseIterable, Sendable, Identifiable {
        case wholeSit = "whole", one = "1", three = "3", five = "5", custom
        var id: Self { self }
    }

    static func storageKey(_ mode: SessionMode) -> String { "guidedStart.\(mode.rawValue)" }
    static let customRange = 1...60
    static let standardCustom = 10

    var choice = Choice.wholeSit
    /// The custom length in minutes, kept while a preset is chosen so it's there to go back to.
    var custom = standardCustom

    init() {}

    init(_ choice: Choice, custom: Int = standardCustom) {
        self.choice = choice
        self.custom = min(Self.customRange.upperBound, max(Self.customRange.lowerBound, custom))
    }

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",")
        guard parts.count == 2, let choice = Choice(rawValue: String(parts[0])), let custom = Int(parts[1]) else { return nil }
        self.init(choice, custom: custom)
    }

    var rawValue: String { "\(choice.rawValue),\(custom)" }

    /// Minutes of guidance from the first breath, its fade included; nil for the whole sit.
    var minutes: Int? {
        switch choice {
        case .wholeSit: nil
        case .custom: custom
        case .one, .three, .five: Int(choice.rawValue)
        }
    }

    /// The practice's guidance as it's saved; always the whole sit for a practice with no paced breath.
    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> GuidedStart {
        guard mode.pattern() != nil else { return GuidedStart() }
        return defaults.string(forKey: storageKey(mode)).flatMap(GuidedStart.init(rawValue:)) ?? GuidedStart()
    }
}
