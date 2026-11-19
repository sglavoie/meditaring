import Foundation
import Testing
@testable import Meditaring

struct SitExportTests {
    let id1 = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    let id2 = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!

    /// A moment in UTC: 2026-11-18 at `hour`:`minute`.
    func date(_ hour: Int, _ minute: Int = 0, day: Int = 18) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    var paused: SitSnapshot {
        SitSnapshot(startedAt: date(13, 30), plannedSeconds: 600, sitSeconds: 660, catchOffsets: [42.5, 300],
                    completed: true, mode: .box, timing: "4-4-4-4",
                    pauses: [SitPause(offset: 120, seconds: 30, cause: .you),
                             SitPause(offset: 400, seconds: 12.25, cause: .headphones)],
                    extraSeconds: 60, moodBefore: -1, moodAfter: 2, note: "calm", uuid: id1)
    }

    var openEnded: SitSnapshot {
        SitSnapshot(startedAt: date(7, day: 17), plannedSeconds: 0, sitSeconds: 900.4, mode: .openAwareness,
                    timing: "", uuid: id2)
    }

    func rows(_ csv: String) -> [String] {
        csv.components(separatedBy: "\r\n")
    }

    @Test func headerRowNamesEveryColumn() {
        let csv = SitExport.csv([])
        #expect(csv == "uuid,started_at,practice,timing,planned_seconds,sat_seconds,after_bell_seconds,completed,returns,return_offsets,pauses,paused_seconds,mood_before,mood_after,word\r\n")
    }

    @Test func aRowHoldsEverySitValue() {
        let lines = rows(SitExport.csv([paused]))
        #expect(lines[1] == "11111111-2222-3333-4444-555555555555,2026-11-18T13:30:00Z,box,4-4-4-4,600,660,60,true,2,42.5;300,2,42.25,-1,2,calm")
        #expect(lines.count == 3 && lines[2].isEmpty)
    }

    @Test func anOpenEndedSitHasNoPlannedLengthAndEmptyOptionals() {
        let lines = rows(SitExport.csv([openEnded]))
        #expect(lines[1] == "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee,2026-11-17T07:00:00Z,openAwareness,,,900.4,0,false,0,,0,0,,,")
    }

    @Test func aSitWithNoIDLeavesItEmpty() {
        var sit = openEnded
        sit.uuid = nil
        #expect(rows(SitExport.csv([sit]))[1].hasPrefix(",2026-11-17T07:00:00Z,"))
    }

    @Test func aCarvedWordIsQuotedAndEscaped() {
        #expect(SitExport.csvField("calm") == "calm")
        #expect(SitExport.csvField("calm, then still") == "\"calm, then still\"")
        #expect(SitExport.csvField("the \"one\" breath") == "\"the \"\"one\"\" breath\"")
        #expect(SitExport.csvField("rain\nthen sun") == "\"rain\nthen sun\"")
        var sit = paused
        sit.note = "rain, \"soft\"\nthen sun"
        #expect(SitExport.csv([sit]).hasSuffix(",-1,2,\"rain, \"\"soft\"\"\nthen sun\"\r\n"))
    }

    @Test func sitsGoOldestFirst() {
        let csv = SitExport.csv([paused, openEnded])
        let lines = rows(csv)
        #expect(lines[1].hasPrefix(id2.uuidString.lowercased()))
        #expect(lines[2].hasPrefix(id1.uuidString.lowercased()))
    }

    @Test func secondsReadPlainly() {
        #expect(SitExport.seconds(600) == "600")
        #expect(SitExport.seconds(12.5) == "12.5")
        #expect(SitExport.seconds(0.1 + 0.2) == "0.3")
        #expect(SitExport.seconds(1.23456) == "1.235")
    }

    @Test func theJSONParsesBackWithEverySitAndLine() throws {
        let whys = [WhyJournal.Line(writtenAt: date(9, day: 10), text: "to sleep better"),
                    WhyJournal.Line(writtenAt: date(8, day: 1), text: "to be kinder"),
                    WhyJournal.Line(writtenAt: date(8, day: 5), text: "")]
        let data = SitExport.json([paused, openEnded], whys: whys, exportedAt: date(20), appVersion: "1.2")
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(root["format"] as? Int == 1)
        #expect(root["exported_at"] as? String == "2026-11-18T20:00:00Z")
        #expect(root["app_version"] as? String == "1.2")

        let sits = try #require(root["sits"] as? [[String: Any]])
        #expect(sits.count == 2)
        let open = sits[0]
        #expect(open["uuid"] as? String == "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee")
        #expect(open["practice"] as? String == "openAwareness")
        #expect(open["planned_seconds"] is NSNull)
        #expect(open["mood_before"] is NSNull)
        #expect(open["mood_after"] is NSNull)
        #expect((open["pauses"] as? [Any])?.isEmpty == true)
        #expect(open["word"] as? String == "")

        let sit = sits[1]
        #expect(Set(sit.keys) == ["uuid", "started_at", "practice", "timing", "planned_seconds", "sat_seconds",
                                  "after_bell_seconds", "completed", "return_offsets", "pauses",
                                  "mood_before", "mood_after", "word"])
        #expect(sit["started_at"] as? String == "2026-11-18T13:30:00Z")
        #expect(sit["timing"] as? String == "4-4-4-4")
        #expect(sit["planned_seconds"] as? Double == 600)
        #expect(sit["sat_seconds"] as? Double == 660)
        #expect(sit["after_bell_seconds"] as? Double == 60)
        #expect(sit["completed"] as? Bool == true)
        #expect(sit["return_offsets"] as? [Double] == [42.5, 300])
        #expect(sit["mood_before"] as? Int == -1)
        #expect(sit["mood_after"] as? Int == 2)
        #expect(sit["word"] as? String == "calm")
        let pauses = try #require(sit["pauses"] as? [[String: Any]])
        #expect(pauses.count == 2)
        #expect(pauses[1]["offset_seconds"] as? Double == 400)
        #expect(pauses[1]["seconds"] as? Double == 12.25)
        #expect(pauses[1]["cause"] as? String == "headphones")

        let why = try #require(root["why"] as? [[String: Any]])
        #expect(why.map { $0["text"] as? String } == ["to be kinder", "", "to sleep better"])
        #expect(why.first?["written_at"] as? String == "2026-11-01T08:00:00Z")
    }

    @Test func theJSONKeepsItsFieldsInOrder() throws {
        let text = String(decoding: SitExport.json([], whys: [], exportedAt: date(20), appVersion: "1.2"), as: UTF8.self)
        let keys = ["\"format\"", "\"exported_at\"", "\"app_version\"", "\"sits\"", "\"why\""]
        let positions = try keys.map { try #require(text.range(of: $0)?.lowerBound) }
        #expect(positions == positions.sorted())
    }
}
