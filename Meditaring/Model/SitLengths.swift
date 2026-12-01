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
        return h == 0 ? String(localized: "\(m) min", comment: "A sit's length as it reads on a button or in a line: minutes only, '45 min'")
            : m == 0 ? String(localized: "\(h) h", comment: "A sit's length as it reads on a button or in a line: whole hours, '2 h'")
            : String(localized: "\(h) h \(m)", comment: "A sit's length as it reads on a button or in a line: hours and minutes, '1 h 30'")
    }
}

/// Which length a practice's page has picked: one of the four shared ones, its own, or none at all.
enum LengthChoice: Hashable, Sendable {
    case preset(Int)
    case custom
    /// No length: the sit goes on until the meditator ends it, and records however long that was.
    case open

    /// The slot `open` is stored as, after the custom one.
    static let openSlot = SitLengths.count + 1

    /// `@AppStorage` key for a practice's choice, stored as the slot 0...3, 4 for custom, or 5 for open.
    static func storageKey(_ scope: String) -> String { "sitLengthChoice.\(scope)" }
    /// `@AppStorage` key for a practice's custom length in minutes.
    static func customKey(_ scope: String) -> String { "sitLengthCustom.\(scope)" }
    static let defaultCustom = 20

    init(slot: Int) {
        self = (0..<SitLengths.count).contains(slot) ? .preset(slot) : slot == Self.openSlot ? .open : .custom
    }

    var slot: Int {
        switch self {
        case .preset(let slot): slot
        case .custom: SitLengths.count
        case .open: Self.openSlot
        }
    }

    /// The sit's length in minutes, or nil for an open-ended one.
    func minutes(lengths: SitLengths, custom: Int) -> Int? {
        switch self {
        case .preset(let slot): lengths[slot]
        case .custom: SitLengths.clamped(custom)
        case .open: nil
        }
    }

    /// A sit split equally between several focuses needs a length to split, so those practices
    /// can't be open-ended. Open awareness, with its one focus, can, and so can a body scan that
    /// sweeps, at its own pace, for as long as the meditator likes.
    static func offersOpen(_ mode: SessionMode, scan: ScanPattern) -> Bool {
        mode.focuses.count <= 1 || (mode.choosesParts && scan == .sweeps)
    }

    static func offersOpen(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Bool {
        offersOpen(mode, scan: ScanPattern.saved(defaults: defaults))
    }

    /// The choice as `mode` can take it: open falls back to the custom length where it isn't offered.
    func available(for mode: SessionMode, scan: ScanPattern) -> LengthChoice {
        self == .open && !Self.offersOpen(mode, scan: scan) ? .custom : self
    }

    func available(for mode: SessionMode, defaults: UserDefaults = .standard) -> LengthChoice {
        available(for: mode, scan: ScanPattern.saved(defaults: defaults))
    }

    /// The choice before lengths could be set: a length in minutes, kept per practice.
    /// A standard length keeps its slot; any other becomes the custom one.
    static func migrating(minutes: Int?) -> (slot: Int, custom: Int) {
        guard let minutes else { return (1, defaultCustom) }
        if let slot = SitLengths.standard.firstIndex(of: minutes) { return (slot, defaultCustom) }
        return (SitLengths.count, SitLengths.clamped(minutes))
    }
}
