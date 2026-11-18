import Foundation
import SwiftData

/// One line, in the meditator's own words, on why they sit. Written once and kept: writing it
/// anew adds an entry rather than replacing the last, so the lines build up over
/// time like a journal. A rewrite within a few minutes of writing corrects the line instead. The latest is the one shown before a sit.
/// An entry with no text clears the line: none is in use until another is written, and the
/// earlier ones stay in the journal.
///
/// Every property has a default because CloudKit sync requires it.
@Model
final class WhyEntry {
    var writtenAt: Date = Date.distantPast
    var text: String = ""

    init(text: String, writtenAt: Date) {
        self.text = text
        self.writtenAt = writtenAt
    }
}

/// When and how the meditator's own reason to sit comes back to them.
///
/// Their own words carry more weight than anything the app could say, so the app never
/// writes one for them; it only offers it back, now and then, as a sit settles in. Shown before
/// every sit it would turn to wallpaper, so it comes on the first sit after it's written, then
/// every few days, never twice in a day.
enum Why {
    /// `@AppStorage` key for showing the line before a sit. On unless turned off.
    static let showsKey = "whyShowsBeforeSit"
    /// `UserDefaults` key for when the line last came back before a sit, on this phone.
    static let lastShownKey = "whyLastShownAt"
    /// One line: long enough for a sentence, short enough to take in at a glance.
    static let limit = 140
    /// The fewest and most calendar days between two showings.
    static let gaps = 3...6
    /// How soon after writing a line a rewrite corrects it, as for a typo, instead of keeping both.
    static let correctionSeconds: Double = 10 * 60
    /// Seconds of the sit it stays on screen, through settling in, before fading.
    static let showsForSeconds: Double = 10

    /// The text as one tidy line: line breaks and runs of spaces become single spaces, and it
    /// stops at `limit` characters.
    static func clean(_ text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return String(words.prefix(limit))
    }

    /// The line in use: the latest one written, unless the latest cleared it.
    static func current(_ entries: [WhyEntry]) -> WhyEntry? {
        guard let latest = entries.max(by: { $0.writtenAt < $1.writtenAt }), !latest.text.isEmpty else { return nil }
        return latest
    }

    /// What writing `text` does to the journal.
    enum Change: Equatable {
        /// Nothing new to keep: it's the same as the current line, or empty with no line to clear.
        case none
        /// A new entry, kept beside the earlier ones. Empty, it clears the line and keeps it under
        /// the earlier ones.
        case add
        /// Rewrites the current entry, written moments ago, as for a typo. Empty, it takes the line back.
        case amend
    }

    static func change(writing text: String, current: (text: String, writtenAt: Date)?, now: Date) -> Change {
        let text = clean(text)
        guard let current else { return text.isEmpty ? .none : .add }
        if text == current.text { return .none }
        // A change of mind later on is kept beside the earlier line, even the same day.
        return now.timeIntervalSince(current.writtenAt) < correctionSeconds ? .amend : .add
    }

    /// Writes `text` into the journal, adding or amending an entry as `change` decides. Empty
    /// text clears the line.
    @discardableResult
    static func write(_ text: String, entries: [WhyEntry], now: Date = .now, context: ModelContext) -> Change {
        let latest = current(entries)
        let change = change(writing: text, current: latest.map { ($0.text, $0.writtenAt) }, now: now)
        switch change {
        case .none: break
        case .add: context.insert(WhyEntry(text: clean(text), writtenAt: now))
        case .amend: latest?.text = clean(text)
        }
        if change != .none { try? context.save() }
        return change
    }

    /// Whether a sit beginning `now` shows the line. It comes on the first sit after it's written,
    /// then once `gap` days have gone by since it last came, and never twice in one day.
    static func shows(writtenAt: Date, lastShownAt: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        guard let lastShownAt, lastShownAt >= writtenAt else { return true }
        guard let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: lastShownAt),
                                                 to: calendar.startOfDay(for: now)).day
        else { return false }
        return days >= gap(after: lastShownAt, calendar: calendar)
    }

    /// Days until the line comes again after it came on `day`. It varies so the line
    /// arrives unannounced rather than on a schedule, and it's the same all day so it's stable.
    static func gap(after day: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: day)
        var random = SplitMix64(seed: UInt64(bitPattern: Int64((start.timeIntervalSince1970 / 86_400).rounded(.down))))
        return random.int(in: gaps)
    }

    /// The line to show before a sit beginning now, or nil when it isn't one of those sits.
    static func forSit(entries: [WhyEntry], now: Date = .now, defaults: UserDefaults = .standard) -> String? {
        guard defaults.object(forKey: showsKey) as? Bool ?? true, let current = current(entries) else { return nil }
        let lastShown = defaults.object(forKey: lastShownKey) as? Date
        return shows(writtenAt: current.writtenAt, lastShownAt: lastShown, now: now) ? current.text : nil
    }

    /// Notes that the line came before a sit, so it waits a few days to come again.
    static func shown(at date: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(date, forKey: lastShownKey)
    }
}

/// The journal of reasons as plain text, oldest first, to keep or share anywhere.
struct WhyJournal {
    struct Line: Equatable {
        var writtenAt: Date
        var text: String
    }

    var lines: [Line]

    init(lines: [Line]) {
        self.lines = lines.filter { !$0.text.isEmpty }.sorted { $0.writtenAt < $1.writtenAt }
    }

    init(_ entries: [WhyEntry]) {
        self.init(lines: entries.map { Line(writtenAt: $0.writtenAt, text: $0.text) })
    }

    static var title: String { String(localized: "Why I meditate", comment: "Settings, Why: the title of the shared journal of the meditator's reasons, at the top of its text and in its file name") }
    static var fileName: String { title + ".txt" }

    /// A title, then each entry's date on one line and its words on the next, a blank line between
    /// entries. It reads well as it is and as Markdown, in Notes, Files, Mail or any text editor.
    func text(locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.locale = locale
        style.timeZone = timeZone
        let entries = lines.map { "\($0.writtenAt.formatted(style))\n\($0.text)" }
        return ([Self.title] + entries).joined(separator: "\n\n") + "\n"
    }
}
