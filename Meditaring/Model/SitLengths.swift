import Foundation

/// The four sit lengths every practice offers, in minutes, set in Settings.
/// Each practice also keeps a fifth, its own custom length, set on its page.
/// Persisted as "3,5,10,15".
struct SitLengths: Sendable, Equatable, RawRepresentable {
    static let storageKey = "sitLengths"
    static let standard = [3, 5, 10, 15]
    /// Up to 9 hours 59 minutes, what the custom dials can reach.
    static let maxHours = 9
    static let range = 1...(maxHours * 60 + 59)
    static let count = standard.count

    private(set) var minutes: [Int]

    init() { minutes = Self.standard }

    /// Anything that isn't four lengths in range falls back to the standard ones.
    init?(rawValue: String) {
        let values = rawValue.split(separator: ",").compactMap { Int($0) }
        guard values.count == Self.count, values.allSatisfy(Self.range.contains) else { return nil }
        minutes = values
    }

    var rawValue: String { minutes.map(String.init).joined(separator: ",") }

    subscript(slot: Int) -> Int {
        get { minutes[slot] }
        set { minutes[slot] = Self.clamped(newValue) }
    }

    static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, range.lowerBound), range.upperBound)
    }

    /// A length as it reads on a button: "45 min", "2 h", "1 h 30".
    static func label(_ minutes: Int) -> String {
        let (h, m) = minutes.quotientAndRemainder(dividingBy: 60)
        return h == 0 ? "\(m) min" : m == 0 ? "\(h) h" : "\(h) h \(m)"
    }
}

/// Which length a practice's page has picked: one of the four shared ones, or its own.
enum LengthChoice: Hashable, Sendable {
    case preset(Int)
    case custom

    /// `@AppStorage` key for a practice's choice, stored as the slot 0...3, or 4 for custom.
    static func storageKey(_ scope: String) -> String { "sitLengthChoice.\(scope)" }
    /// `@AppStorage` key for a practice's custom length in minutes.
    static func customKey(_ scope: String) -> String { "sitLengthCustom.\(scope)" }
    static let defaultCustom = 20

    init(slot: Int) {
        self = (0..<SitLengths.count).contains(slot) ? .preset(slot) : .custom
    }

    var slot: Int {
        if case .preset(let slot) = self { slot } else { SitLengths.count }
    }

    func minutes(lengths: SitLengths, custom: Int) -> Int {
        switch self {
        case .preset(let slot): lengths[slot]
        case .custom: SitLengths.clamped(custom)
        }
    }

    /// The choice before lengths could be set: a length in minutes, kept per practice.
    /// A standard length keeps its slot; any other becomes the custom one.
    static func migrating(minutes: Int?) -> (slot: Int, custom: Int) {
        guard let minutes else { return (1, defaultCustom) }
        if let slot = SitLengths.standard.firstIndex(of: minutes) { return (slot, defaultCustom) }
        return (SitLengths.count, SitLengths.clamped(minutes))
    }
}
