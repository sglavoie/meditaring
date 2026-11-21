import Foundation
import SwiftData

/// Puts a complete copy (`SitExport.json`) back into the app, as after a lost phone without iCloud
/// or a start over regretted.
///
/// A restore only adds: a sit already here (the same `uuid`, or for a sit without one, the same
/// start to the second) is left as it is, and so is a line on why you sit written at the same moment
/// with the same words. Nothing is replaced or taken away, so restoring the same copy twice changes
/// nothing the second time. The CSV isn't read: it leaves out the pauses' details and the lines on
/// why you sit, so it isn't a complete copy.
///
/// A copy is read whole before anything is added: if any of it can't be read, none of it goes in.
/// Restored sits aren't saved to Apple Health, which only hears of sits sat on this phone.
enum SitImport {
    enum Failure: Error, Equatable {
        /// Not a Meditaring copy: not JSON, or without `format` and `sits`.
        case notACopy
        /// Written by a later Meditaring: a later `format`, or a practice or pause cause this
        /// version doesn't know.
        case newer
        /// A Meditaring copy with a value that can't be a sit's, such as a missing start or a
        /// rating outside -3 to 3.
        case damaged
    }

    /// Every sit and line on why you sit in a copy, as the file holds them.
    struct Copy: Equatable {
        var sits: [SitSnapshot]
        var whys: [WhyJournal.Line]
    }

    /// What restoring a copy would add, and how many of its sits are here already.
    struct Plan: Equatable {
        var sits: [SitSnapshot]
        var whys: [WhyJournal.Line]
        var sitsAlreadyHere: Int

        var addsNothing: Bool { sits.isEmpty && whys.isEmpty }
    }

    // MARK: Reading

    static func read(_ data: Data) throws(Failure) -> Copy {
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data), let format = header.format, header.hasSits
        else { throw .notACopy }
        guard format <= SitExport.format else { throw .newer }
        let file: File
        do {
            file = try decoder.decode(File.self, from: data)
        } catch let failure as Failure {
            throw failure
        } catch {
            throw .damaged
        }
        return Copy(sits: file.sits.map(\.sit), whys: file.why.map(\.line))
    }

    /// Only what tells a copy apart, so any JSON can be asked.
    private struct Header: Decodable {
        var format: Int?
        var hasSits: Bool

        enum CodingKeys: String, CodingKey { case format, sits }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            format = try? c.decodeIfPresent(Int.self, forKey: .format)
            hasSits = c.contains(.sits)
        }
    }

    private struct File: Decodable {
        var sits: [SitRecord]
        var why: [WhyRecord]

        enum CodingKeys: String, CodingKey { case sits, why }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            sits = try c.decode([SitRecord].self, forKey: .sits)
            why = try c.decodeIfPresent([WhyRecord].self, forKey: .why) ?? []
        }
    }

    /// A sit as `SitExport.SitRecord` writes it. Only its start, practice, length and whether it
    /// reached the bell must be there; anything else left out reads as a sit without it, so a copy
    /// trimmed by hand still restores.
    private struct SitRecord: Decodable {
        var sit: SitSnapshot

        typealias CodingKeys = SitExport.SitRecord.CodingKeys

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let uuid = try c.decodeIfPresent(String.self, forKey: .uuid).map(SitImport.uuid)
            guard let mode = SessionMode(rawValue: try c.decode(String.self, forKey: .practice)) else { throw Failure.newer }
            let planned = try c.decodeIfPresent(Double.self, forKey: .plannedSeconds) ?? 0
            let sat = try c.decode(Double.self, forKey: .satSeconds)
            let afterBell = try c.decodeIfPresent(Double.self, forKey: .afterBellSeconds) ?? 0
            let moods = try [CodingKeys.moodBefore, .moodAfter].map { try c.decodeIfPresent(Int.self, forKey: $0) }
            guard planned >= 0, sat >= 0, (0...sat).contains(afterBell),
                  moods.allSatisfy({ $0 == nil || Mood(stored: $0) != nil })
            else { throw Failure.damaged }
            sit = SitSnapshot(startedAt: try SitImport.date(c.decode(String.self, forKey: .startedAt)),
                              plannedSeconds: planned, sitSeconds: sat,
                              catchOffsets: try c.decodeIfPresent([Double].self, forKey: .returnOffsets) ?? [],
                              completed: try c.decode(Bool.self, forKey: .completed), mode: mode,
                              timing: try c.decodeIfPresent(String.self, forKey: .timing) ?? "",
                              pauses: try (c.decodeIfPresent([PauseRecord].self, forKey: .pauses) ?? []).map(\.pause),
                              extraSeconds: afterBell, moodBefore: moods[0], moodAfter: moods[1],
                              note: try c.decodeIfPresent(String.self, forKey: .word) ?? "", uuid: uuid)
        }
    }

    private struct PauseRecord: Decodable {
        var pause: SitPause

        typealias CodingKeys = SitExport.PauseRecord.CodingKeys

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            guard let cause = PauseCause(rawValue: try c.decode(String.self, forKey: .cause)) else { throw Failure.newer }
            let offset = try c.decode(Double.self, forKey: .offsetSeconds)
            let seconds = try c.decode(Double.self, forKey: .seconds)
            guard offset >= 0, seconds >= 0 else { throw Failure.damaged }
            pause = SitPause(offset: offset, seconds: seconds, cause: cause)
        }
    }

    private struct WhyRecord: Decodable {
        var line: WhyJournal.Line

        typealias CodingKeys = SitExport.WhyRecord.CodingKeys

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            line = WhyJournal.Line(writtenAt: try SitImport.date(c.decode(String.self, forKey: .writtenAt)),
                                   text: Why.clean(try c.decode(String.self, forKey: .text)))
        }
    }

    /// "2026-11-18T13:30:00Z", as the export writes it, or with fractions of a second.
    static func date(_ text: String) throws(Failure) -> Date {
        if let date = try? Date(text, strategy: .iso8601) { return date }
        if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
        throw .damaged
    }

    static func uuid(_ text: String) throws(Failure) -> UUID {
        guard let uuid = UUID(uuidString: text) else { throw .damaged }
        return uuid
    }

    // MARK: Restoring

    /// What `copy` adds to the sits and lines already here: every sit and line not here yet,
    /// each once, oldest first.
    static func plan(_ copy: Copy, sits here: [SitSnapshot], whys whysHere: [WhyJournal.Line]) -> Plan {
        var ids = Set(here.compactMap(\.uuid))
        var starts = Set(here.map { second($0.startedAt) })
        var adding: [SitSnapshot] = []
        var alreadyHere = 0
        for sit in SitExport.oldestFirst(copy.sits) {
            let known = sit.uuid.map(ids.contains) ?? starts.contains(second(sit.startedAt))
            if known {
                alreadyHere += 1
                continue
            }
            adding.append(sit)
            if let id = sit.uuid { ids.insert(id) }
            starts.insert(second(sit.startedAt))
        }

        var lines = Set(whysHere.map { LineKey(second: second($0.writtenAt), text: $0.text) })
        let whys = copy.whys.sorted { $0.writtenAt < $1.writtenAt }.filter {
            lines.insert(LineKey(second: second($0.writtenAt), text: $0.text)).inserted
        }
        return Plan(sits: adding, whys: whys, sitsAlreadyHere: alreadyHere)
    }

    /// Adds the plan's sits and lines, and saves. On a throw nothing has been saved; the caller
    /// rolls the context back.
    static func restore(_ plan: Plan, context: ModelContext) throws {
        plan.sits.forEach { context.insert($0.makeSit()) }
        plan.whys.forEach { context.insert(WhyEntry(text: $0.text, writtenAt: $0.writtenAt)) }
        try context.save()
    }

    private struct LineKey: Hashable {
        var second: Int64
        var text: String
    }

    /// The whole second a moment falls in: the export keeps no finer, so a sit here and its
    /// restored copy may differ below it.
    private static func second(_ date: Date) -> Int64 {
        Int64(date.timeIntervalSince1970.rounded(.down))
    }
}
