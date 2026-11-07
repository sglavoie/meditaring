import Foundation

/// The recorded sets of breaths in the app, each a few calm breaths by one person in one sitting:
/// inhales, the short second sips of a cyclic sigh, and exhales, with any number of takes of each.
/// Bundled as "breath-<set>--<take>.m4a" (`just breath` names them), where a take is named for its
/// kind and the seconds it was breathed for: "inhale-3", "top-up", "exhale-12", or "exhale-6-2"
/// for a second take of a 6 s exhale. A sit with a 6 s exhale plays the set's 6 s exhales, as recorded.
///
/// Like the spoken focus names, each sit breathes with one set, and the next sit of that practice
/// with another. Within a sit the set's takes take turns, so no two breaths in a row sound the same.
struct BreathSets: Sendable, Equatable {
    enum Kind: String, CaseIterable, Sendable {
        case inhale
        case topUp = "top-up"
        case exhale
    }

    /// The takes each set has, by set name, then kind, in name order: "inhale-2", "inhale-3"…
    let takes: [String: [Kind: [String]]]

    static let prefix = "breath-"

    init(takes: [String: [Kind: [String]]]) {
        self.takes = takes
    }

    /// Every set bundled with the app.
    init(bundle: Bundle = .main) {
        var takes: [String: [Kind: [String]]] = [:]
        for url in bundle.urls(forResourcesWithExtension: FocusClips.fileExtension, subdirectory: nil) ?? [] {
            if let (set, kind, take) = Self.parse(url.deletingPathExtension().lastPathComponent) {
                takes[set, default: [:]][kind, default: []].append(take)
            }
        }
        self.takes = takes.mapValues { $0.mapValues { $0.sorted(using: KeyPathComparator(\.self, comparator: .localizedStandard)) } }
    }

    /// Read once: the bundle doesn't change while the app runs.
    static let bundled = BreathSets()

    static func parse(_ name: String) -> (set: String, kind: Kind, take: String)? {
        // Looked for past the prefix, whose own dash could otherwise start the separator.
        guard name.hasPrefix(prefix) else { return nil }
        let afterPrefix = name.index(name.startIndex, offsetBy: prefix.count)
        guard let range = name.range(of: VoiceSets.separator, range: afterPrefix..<name.endIndex) else { return nil }
        let set = String(name[afterPrefix..<range.lowerBound])
        let take = String(name[range.upperBound...])
        guard !set.isEmpty, let kind = kind(of: take) else { return nil }
        return (set, kind, take)
    }

    /// "exhale", "exhale-6" and "exhale-6-2" are exhales; "exhale-long" and "exhaled" aren't anything.
    static func kind(of take: String) -> Kind? {
        Kind.allCases.first { kind in
            guard take.hasPrefix(kind.rawValue) else { return false }
            let numbers = take.dropFirst(kind.rawValue.count)
            guard !numbers.isEmpty else { return true }
            guard numbers.first == "-" else { return false }
            let parts = numbers.dropFirst().split(separator: "-", omittingEmptySubsequences: false)
            return parts.count <= 2 && parts.allSatisfy { !$0.isEmpty && Int($0) != nil }
        }
    }

    /// The seconds a take was breathed for, from its name: 6 for "exhale-6" and "exhale-6-2".
    /// Nil for a top-up, which is always a short sip: "top-up-2" is its second take.
    static func seconds(of take: String) -> Int? {
        guard let kind = kind(of: take), kind != .topUp else { return nil }
        return take.dropFirst(kind.rawValue.count + 1).split(separator: "-").first.flatMap { Int($0) }
    }

    static func resourceName(set: String, take: String) -> String { prefix + set + VoiceSets.separator + take }

    /// The sets a sit can breathe with: those with at least an inhale and an exhale.
    var usable: [String] {
        takes.filter { $0.value[.inhale]?.isEmpty == false && $0.value[.exhale]?.isEmpty == false }.keys.sorted()
    }

    var isAvailable: Bool { !usable.isEmpty }

    /// Picks the set a sit breathes with, other than `last` when there is a choice. A cyclic sigh
    /// prefers sets that recorded its top-up sip.
    func choose(needsTopUp: Bool, avoiding last: String?, using random: inout some RandomNumberGenerator) -> String? {
        var candidates = usable
        if needsTopUp {
            let withTopUp = candidates.filter { takes[$0]?[.topUp]?.isEmpty == false }
            if !withTopUp.isEmpty { candidates = withTopUp }
        }
        let fresh = candidates.count > 1 ? candidates.filter { $0 != last } : candidates
        return fresh.randomElement(using: &random)
    }

    /// The recordings of one set, by kind.
    func urls(set: String, bundle: Bundle = .main) -> [Kind: [URL]] {
        (takes[set] ?? [:]).mapValues { names in
            names.compactMap {
                bundle.url(forResource: Self.resourceName(set: set, take: $0), withExtension: FocusClips.fileExtension)
            }
        }
    }

    /// `UserDefaults` key for the set a practice last breathed with, so the next sit picks another.
    static func lastSetKey(_ mode: SessionMode) -> String { "breathSet.last.\(mode.rawValue)" }
}
