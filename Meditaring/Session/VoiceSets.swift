import Foundation

/// The recorded sets of focus names in the app, each a full reading of the lines by one voice in
/// one sitting. Bundled as "<set>--<line>.m4a" (`just voice` names them), since the bundle has no folders.
///
/// Each sit reads from one set, so its voice stays consistent, and the next sit of that practice
/// reads from another, so the same words don't always sound the same.
struct VoiceSets: Sendable, Equatable {
    /// The lines each set has recorded, by set name.
    let lines: [String: Set<String>]

    static let separator = "--"

    init(lines: [String: Set<String>]) {
        self.lines = lines
    }

    /// Every set bundled with the app.
    init(bundle: Bundle = .main) {
        var lines: [String: Set<String>] = [:]
        for url in bundle.urls(forResourcesWithExtension: FocusClips.fileExtension, subdirectory: nil) ?? [] {
            if let (set, line) = Self.parse(url.deletingPathExtension().lastPathComponent) {
                lines[set, default: []].insert(line)
            }
        }
        self.lines = lines
    }

    /// Nil for a breath recording (`BreathSets`), which shares the bundle and the naming.
    static func parse(_ name: String) -> (set: String, line: String)? {
        guard !name.hasPrefix(BreathSets.prefix), let range = name.range(of: separator) else { return nil }
        let set = String(name[..<range.lowerBound]), line = String(name[range.upperBound...])
        return set.isEmpty || line.isEmpty ? nil : (set, line)
    }

    static func resourceName(set: String, line: String) -> String { set + separator + line }

    /// The set a sit reads from, and the set each of its lines comes from (nil where no set has it).
    struct Choice: Sendable, Equatable {
        var set: String?
        var sources: [String?]
    }

    /// Picks one set for a sit that says `needed`: one of those that cover the most of its lines,
    /// other than `last` when there is a choice. A line that set lacks comes from another set.
    func choose(for needed: [String], avoiding last: String?,
                using random: inout some RandomNumberGenerator) -> Choice {
        let coverage = lines.mapValues { have in needed.filter(have.contains).count }.filter { $0.value > 0 }
        guard let best = coverage.values.max() else {
            return Choice(set: nil, sources: needed.map { _ in nil })
        }
        let complete = coverage.filter { $0.value == best }.keys.sorted()
        let fresh = complete.count > 1 ? complete.filter { $0 != last } : complete
        let set = fresh.randomElement(using: &random)!
        let sources = needed.map { line -> String? in
            if lines[set]?.contains(line) == true { return set }
            return lines.keys.sorted().filter { lines[$0]!.contains(line) }.randomElement(using: &random)
        }
        return Choice(set: set, sources: sources)
    }

    /// The recording of one line from one set.
    static func url(set: String, line: String, bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: resourceName(set: set, line: line), withExtension: FocusClips.fileExtension)
    }

    /// `UserDefaults` key for the set a practice last read from, so the next sit picks another.
    static func lastSetKey(_ mode: SessionMode) -> String { "voiceSet.last.\(mode.rawValue)" }
}
