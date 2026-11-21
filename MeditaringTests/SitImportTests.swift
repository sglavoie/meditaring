import Foundation
import SwiftData
import Testing
@testable import Meditaring

@MainActor
struct SitImportTests {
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
                    extraSeconds: 60, moodBefore: -1, moodAfter: 2, note: "rain, \"soft\"\nthen sun", uuid: id1)
    }

    var openEnded: SitSnapshot {
        SitSnapshot(startedAt: date(7, day: 17), plannedSeconds: 0, sitSeconds: 900.4, mode: .openAwareness,
                    timing: "", uuid: id2)
    }

    let whys = [WhyJournal.Line(writtenAt: Date(timeIntervalSince1970: 1_790_000_000), text: "to be kinder"),
                WhyJournal.Line(writtenAt: Date(timeIntervalSince1970: 1_790_100_000), text: ""),
                WhyJournal.Line(writtenAt: Date(timeIntervalSince1970: 1_790_200_000), text: "to sleep better")]

    func json(_ text: String) -> Data { Data(text.utf8) }

    /// A one-sit copy with `fields` in place of the sit's own.
    func file(sit fields: String, format: Int = 1) -> Data {
        json(#"{"format": \#(format), "sits": [{\#(fields)}]}"#)
    }

    // MARK: Reading

    @Test func anExportReadsBackAsItWasWritten() throws {
        let data = SitExport.json([paused, openEnded], whys: whys, exportedAt: date(20), appVersion: "1.1")
        let copy = try SitImport.read(data)
        #expect(copy.sits == [openEnded, paused])
        #expect(copy.whys == whys)
    }

    @Test func aSitNeedsOnlyItsStartPracticeLengthAndBell() throws {
        let copy = try SitImport.read(file(sit: #""started_at": "2026-11-18T13:30:00Z", "practice": "natural", "sat_seconds": 300, "completed": true"#))
        #expect(copy.sits == [SitSnapshot(startedAt: date(13, 30), plannedSeconds: 0, sitSeconds: 300, completed: true,
                                          mode: .natural, timing: "")])
        #expect(copy.whys.isEmpty)
    }

    @Test func fractionsOfASecondAreRead() throws {
        let copy = try SitImport.read(file(sit: #""started_at": "2026-11-18T13:30:00.250Z", "practice": "natural", "sat_seconds": 300, "completed": true"#))
        #expect(copy.sits.first?.startedAt == date(13, 30).addingTimeInterval(0.25))
    }

    @Test func anythingButACopyIsTurnedAway() {
        for text in ["", "not json", "[]", #"{"sits": []}"#, #"{"format": 1}"#, #"{"format": "one", "sits": []}"#,
                     "uuid,started_at,practice\r\n"] {
            #expect(throws: SitImport.Failure.notACopy) { try SitImport.read(json(text)) }
        }
    }

    @Test func aLaterCopyAsksForALaterApp() {
        let sit = #""started_at": "2026-11-18T13:30:00Z", "practice": "natural", "sat_seconds": 300, "completed": true"#
        #expect(throws: SitImport.Failure.newer) { try SitImport.read(file(sit: sit, format: 2)) }
        #expect(throws: SitImport.Failure.newer) {
            try SitImport.read(file(sit: #""started_at": "2026-11-18T13:30:00Z", "practice": "walking", "sat_seconds": 300, "completed": true"#))
        }
        #expect(throws: SitImport.Failure.newer) {
            try SitImport.read(file(sit: sit + #", "pauses": [{"offset_seconds": 1, "seconds": 2, "cause": "doorbell"}]"#))
        }
    }

    @Test func aDamagedSitStopsTheWholeCopy() {
        let base = #""practice": "natural", "sat_seconds": 300, "completed": true"#
        let damaged = [
            base,
            #""started_at": "yesterday", "# + base,
            #""started_at": "2026-11-18T13:30:00Z", "uuid": "not-a-uuid", "# + base,
            #""started_at": "2026-11-18T13:30:00Z", "mood_after": 4, "# + base,
            #""started_at": "2026-11-18T13:30:00Z", "after_bell_seconds": 400, "# + base,
            #""started_at": "2026-11-18T13:30:00Z", "practice": "natural", "sat_seconds": -1, "completed": true"#,
            #""started_at": "2026-11-18T13:30:00Z", "practice": "natural", "sat_seconds": "long", "completed": true"#,
        ]
        for fields in damaged {
            #expect(throws: SitImport.Failure.damaged) { try SitImport.read(file(sit: fields)) }
        }
    }

    @Test func linesOnWhyYouSitAreTidied() throws {
        let copy = try SitImport.read(json(#"{"format": 1, "sits": [], "why": [{"written_at": "2026-11-01T08:00:00Z", "text": "to  be\nkinder"}]}"#))
        #expect(copy.whys.map(\.text) == ["to be kinder"])
    }

    // MARK: Planning

    @Test func onlyWhatIsntHereYetIsAdded() {
        var here = paused
        here.note = "changed since"
        let copy = SitImport.Copy(sits: [paused, openEnded], whys: whys)
        let plan = SitImport.plan(copy, sits: [here], whys: [whys[0]])
        #expect(plan.sits == [openEnded])
        #expect(plan.sitsAlreadyHere == 1)
        #expect(plan.whys == [whys[1], whys[2]])
    }

    @Test func aSitWithoutAnIDIsKnownByItsStart() {
        var here = openEnded
        here.uuid = nil
        here.startedAt = here.startedAt.addingTimeInterval(0.6)
        var copied = openEnded
        copied.uuid = nil
        var later = copied
        later.startedAt = later.startedAt.addingTimeInterval(1)
        let plan = SitImport.plan(SitImport.Copy(sits: [copied, later], whys: []), sits: [here], whys: [])
        #expect(plan.sits == [later])
        #expect(plan.sitsAlreadyHere == 1)
    }

    @Test func aSitTwiceInTheCopyIsAddedOnce() {
        let plan = SitImport.plan(SitImport.Copy(sits: [paused, paused], whys: whys + whys), sits: [], whys: [])
        #expect(plan.sits == [paused])
        #expect(plan.sitsAlreadyHere == 1)
        #expect(plan.whys == whys)
    }

    @Test func aCopyOfWhatsHereAddsNothing() {
        let plan = SitImport.plan(SitImport.Copy(sits: [paused], whys: whys), sits: [paused], whys: whys)
        #expect(plan.addsNothing)
    }

    // MARK: Restoring

    @Test func restoringPutsBackEverySitAndLine() throws {
        let container = try TestStore.container(for: Sit.self, WhyEntry.self)
        let context = container.mainContext
        let data = SitExport.json([paused, openEnded], whys: whys, exportedAt: date(20), appVersion: "1.1")
        let plan = SitImport.plan(try SitImport.read(data), sits: [], whys: [])
        try SitImport.restore(plan, context: context)

        let sits = try context.fetch(FetchDescriptor<Sit>(sortBy: [SortDescriptor(\.startedAt)]))
        #expect(sits.map(\.snapshot) == [openEnded, paused])
        let entries = try context.fetch(FetchDescriptor<WhyEntry>(sortBy: [SortDescriptor(\.writtenAt)]))
        #expect(entries.map { WhyJournal.Line(writtenAt: $0.writtenAt, text: $0.text) } == whys)

        // The same copy again adds nothing.
        let again = SitImport.plan(try SitImport.read(data), sits: sits.map(\.snapshot),
                                   whys: entries.map { WhyJournal.Line(writtenAt: $0.writtenAt, text: $0.text) })
        #expect(again.addsNothing)
        #expect(again.sitsAlreadyHere == 2)
    }

    @Test func aRestoredSitWithoutAnIDIsGivenOne() throws {
        let container = try TestStore.container(for: Sit.self, WhyEntry.self)
        let context = container.mainContext
        var sit = openEnded
        sit.uuid = nil
        try SitImport.restore(SitImport.plan(SitImport.Copy(sits: [sit], whys: []), sits: [], whys: []), context: context)
        #expect(try context.fetch(FetchDescriptor<Sit>()).first?.uuid != nil)
    }
}
