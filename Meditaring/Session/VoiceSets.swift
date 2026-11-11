import Foundation

/// The recorded sets of focus names in the app's language, each a full reading of the lines by one
/// voice in one sitting. Bundled as "<lang>--<set>--<line>.m4a" (`just voice` names them), since
/// the bundle has no folders; only the app's language is read, and a language with no recordings
/// leaves every line to the synthesized voice (`FocusSpeech`).
///
/// Each sit reads from one set, so its voice stays consistent, and the next sit of that practice
/// reads from another, so the same words don't always sound the same.
struct VoiceSets: Sendable, Equatable {
    /// The lines each set has recorded, by set name.
    let lines: [String: Set<String>]

    static let separator = "--"

    /// The language the app shows, and so the one its voice speaks: "en", "fr" or "es". iOS
    /// relaunches the app when it changes.
    static var appLanguage: String {
        Bundle.main.preferredLocalizations.first.map { String($0.prefix { $0 != "-" && $0 != "_" }) } ?? "en"
    }

    init(lines: [String: Set<String>]) {
        self.lines = lines
    }

    /// Every set bundled with the app in `language`.
    init(bundle: Bundle = .main, language: String = VoiceSets.appLanguage) {
        var lines: [String: Set<String>] = [:]
        for url in bundle.urls(forResourcesWithExtension: FocusClips.fileExtension, subdirectory: nil) ?? [] {
            if let clip = Self.parse(url.deletingPathExtension().lastPathComponent), clip.language == language {
                lines[clip.set, default: []].insert(clip.line)
            }
        }
        self.lines = lines
    }

    /// Nil for a breath recording (`BreathSets`), which shares the bundle and the separator.
    static func parse(_ name: String) -> (language: String, set: String, line: String)? {
        guard !name.hasPrefix(BreathSets.prefix) else { return nil }
        let parts = name.components(separatedBy: separator)
        guard parts.count == 3, !parts.contains(where: \.isEmpty) else { return nil }
        return (parts[0], parts[1], parts[2])
    }

    static func resourceName(language: String, set: String, line: String) -> String {
        [language, set, line].joined(separator: separator)
    }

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

    /// The recording of one line from one set in `language`.
    static func url(set: String, line: String, language: String = VoiceSets.appLanguage,
                    bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: resourceName(language: language, set: set, line: line),
                   withExtension: FocusClips.fileExtension)
    }

    /// `UserDefaults` key for the set a practice last read from, so the next sit picks another.
    static func lastSetKey(_ mode: SessionMode) -> String { "voiceSet.last.\(mode.rawValue)" }
}
