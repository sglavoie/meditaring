import Foundation

/// Every sit, and the lines on why you sit, as files to keep outside the app: a CSV for
/// spreadsheets and a JSON file as a complete copy.
///
/// Column and field names are English and never change, since they're read by tools, not people.
/// Times are ISO 8601 in UTC: a sit keeps only the moment it began, not the time zone it was sat
/// in, so the export gives that moment and claims no offset. Seconds are plain numbers, rounded to
/// the millisecond, with a dot whatever the language.
enum SitExport {
    /// The JSON's layout. Raised only if a field changes meaning or goes; adding one keeps it.
    static let format = 1

    static let csvColumns = ["uuid", "started_at", "practice", "timing", "planned_seconds", "sat_seconds",
                             "after_bell_seconds", "completed", "returns", "return_offsets", "pauses",
                             "paused_seconds", "mood_before", "mood_after", "word"]

    static var fileTitle: String {
        String(localized: "Meditaring sits", comment: "Settings, Your sits: the exported sits' file name, before its .csv or .json ending")
    }
    static var csvFileName: String { fileTitle + ".csv" }
    static var jsonFileName: String { fileTitle + ".json" }

    // MARK: CSV

    /// One row per sit, oldest first, under a header row. Fields are quoted and escaped as RFC 4180
    /// says, and every line ends in CRLF.
    static func csv(_ sits: [SitSnapshot]) -> String {
        let rows = [csvColumns] + oldestFirst(sits).map(csvRow)
        return rows.map { $0.map(csvField).joined(separator: ",") + "\r\n" }.joined()
    }

    static func csvRow(_ sit: SitSnapshot) -> [String] {
        let id: String = sit.uuid.map(uuid) ?? ""
        let plannedSeconds: String = planned(sit).map(seconds) ?? ""
        let returnOffsets: String = sit.catchOffsets.map(seconds).joined(separator: ";")
        let pausedSeconds: Double = sit.pauses.reduce(0) { $0 + $1.seconds }
        let moodBefore: String = sit.moodBefore.map { String($0) } ?? ""
        let moodAfter: String = sit.moodAfter.map { String($0) } ?? ""
        var row: [String] = [id, timestamp(sit.startedAt), sit.mode.rawValue, sit.timing, plannedSeconds]
        row += [seconds(sit.sitSeconds), seconds(sit.extraSeconds), sit.completed ? "true" : "false"]
        row += [String(sit.catchOffsets.count), returnOffsets, String(sit.pauses.count), seconds(pausedSeconds)]
        row += [moodBefore, moodAfter, sit.note]
        return row
    }

    /// A field as RFC 4180 has it: quoted when it holds a comma, a quote or a line break, with its
    /// quotes doubled.
    static func csvField(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: JSON

    /// Every field of a sit. Empty optional values are written as null rather than left out, so
    /// each sit has the same fields.
    struct SitRecord: Encodable {
        var sit: SitSnapshot

        enum CodingKeys: String, CodingKey {
            case uuid, practice, timing, completed, pauses, word
            case startedAt = "started_at"
            case plannedSeconds = "planned_seconds"
            case satSeconds = "sat_seconds"
            case afterBellSeconds = "after_bell_seconds"
            case returnOffsets = "return_offsets"
            case moodBefore = "mood_before"
            case moodAfter = "mood_after"
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(sit.uuid.map(SitExport.uuid), forKey: .uuid)
            try c.encode(timestamp(sit.startedAt), forKey: .startedAt)
            try c.encode(sit.mode.rawValue, forKey: .practice)
            try c.encode(sit.timing, forKey: .timing)
            try c.encode(planned(sit).map(rounded), forKey: .plannedSeconds)
            try c.encode(rounded(sit.sitSeconds), forKey: .satSeconds)
            try c.encode(rounded(sit.extraSeconds), forKey: .afterBellSeconds)
            try c.encode(sit.completed, forKey: .completed)
            try c.encode(sit.catchOffsets.map(rounded), forKey: .returnOffsets)
            try c.encode(sit.pauses.map(PauseRecord.init), forKey: .pauses)
            try c.encode(sit.moodBefore, forKey: .moodBefore)
            try c.encode(sit.moodAfter, forKey: .moodAfter)
            try c.encode(sit.note, forKey: .word)
        }
    }

    struct PauseRecord: Encodable {
        var offsetSeconds: Double
        var seconds: Double
        var cause: String

        init(_ pause: SitPause) {
            offsetSeconds = rounded(pause.offset)
            seconds = rounded(pause.seconds)
            cause = pause.cause.rawValue
        }

        enum CodingKeys: String, CodingKey {
            case seconds, cause
            case offsetSeconds = "offset_seconds"
        }
    }

    /// A line on why you sit. An empty one marks when the line was cleared.
    struct WhyRecord: Encodable {
        var writtenAt: String
        var text: String

        enum CodingKeys: String, CodingKey {
            case text
            case writtenAt = "written_at"
        }
    }

    /// `format`, `exported_at`, `app_version`, then every sit and every line on why you sit,
    /// each oldest first. The top level keeps that order; within a sit, fields are sorted.
    static func json(_ sits: [SitSnapshot], whys: [WhyJournal.Line], exportedAt: Date = .now,
                     appVersion: String = SitExport.appVersion) -> Data {
        let records = oldestFirst(sits).map(SitRecord.init)
        let lines = whys.sorted { $0.writtenAt < $1.writtenAt }.map { WhyRecord(writtenAt: timestamp($0.writtenAt), text: $0.text) }
        let fields: [(String, String)] = [
            ("format", encoded(format)),
            ("exported_at", encoded(timestamp(exportedAt))),
            ("app_version", encoded(appVersion)),
            ("sits", encoded(records)),
            ("why", encoded(lines)),
        ]
        // Each value is indented one level, as the encoder would inside an object.
        let body = fields.map { key, value in
            "  \"\(key)\" : " + value.replacingOccurrences(of: "\n", with: "\n  ")
        }
        return Data(("{\n" + body.joined(separator: ",\n") + "\n}\n").utf8)
    }

    private static func encoded(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // Every value is a string, a whole number, a Boolean or a finite double, so encoding can't fail.
        let data = (try? encoder.encode(value)) ?? Data("null".utf8)
        return String(decoding: data, as: UTF8.self)
    }

    static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    // MARK: Values

    static func oldestFirst(_ sits: [SitSnapshot]) -> [SitSnapshot] {
        sits.enumerated().sorted { ($0.element.startedAt, $0.offset) < ($1.element.startedAt, $1.offset) }.map(\.element)
    }

    /// Nil for an open-ended sit, which has no set length.
    static func planned(_ sit: SitSnapshot) -> Double? {
        sit.plannedSeconds > 0 ? sit.plannedSeconds : nil
    }

    static func uuid(_ uuid: UUID) -> String {
        uuid.uuidString.lowercased()
    }

    /// "2026-11-18T13:30:00Z".
    static func timestamp(_ date: Date) -> String {
        date.formatted(.iso8601)
    }

    static func rounded(_ seconds: Double) -> Double {
        (seconds * 1000).rounded() / 1000
    }

    /// "600", "12.5": no trailing ".0", and a dot in every language.
    static func seconds(_ value: Double) -> String {
        let value = rounded(value)
        return value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
    }
}
