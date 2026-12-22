import Foundation
import SwiftData
import Testing
@testable import Meditaring

/// A sit's stored values, held apart from any store so they can be checked after a migration.
private struct StoredSit: Equatable {
    var startedAt: Date
    var plannedSeconds: Double
    var sitSeconds: Double
    var extraSeconds: Double
    var catchOffsets: [Double]
    var completed: Bool
    var modeRawValue: String
    var timing: String
    var pauseOffsets: [Double]
    var pauseSeconds: [Double]
    var pauseCauses: [String]
    var moodBefore: Int?
    var moodAfter: Int?
    var note: String

    init(_ sit: Sit) {
        self.init(startedAt: sit.startedAt, plannedSeconds: sit.plannedSeconds, sitSeconds: sit.sitSeconds,
                  extraSeconds: sit.extraSeconds, catchOffsets: sit.catchOffsets, completed: sit.completed,
                  modeRawValue: sit.modeRawValue, timing: sit.timing, pauseOffsets: sit.pauseOffsets,
                  pauseSeconds: sit.pauseSeconds, pauseCauses: sit.pauseCauses, moodBefore: sit.moodBefore,
                  moodAfter: sit.moodAfter, note: sit.note)
    }

    init(startedAt: Date, plannedSeconds: Double, sitSeconds: Double, extraSeconds: Double, catchOffsets: [Double],
         completed: Bool, modeRawValue: String, timing: String, pauseOffsets: [Double], pauseSeconds: [Double],
         pauseCauses: [String], moodBefore: Int?, moodAfter: Int?, note: String) {
        self.startedAt = startedAt
        self.plannedSeconds = plannedSeconds
        self.sitSeconds = sitSeconds
        self.extraSeconds = extraSeconds
        self.catchOffsets = catchOffsets
        self.completed = completed
        self.modeRawValue = modeRawValue
        self.timing = timing
        self.pauseOffsets = pauseOffsets
        self.pauseSeconds = pauseSeconds
        self.pauseCauses = pauseCauses
        self.moodBefore = moodBefore
        self.moodAfter = moodAfter
        self.note = note
    }
}

private struct StoredWhy: Equatable {
    var writtenAt: Date
    var text: String
}

struct SitIdentityTests {
    // MARK: Migration from a 1.1 store on disk

    private static let oldSits: [StoredSit] = [
        StoredSit(startedAt: Date(timeIntervalSince1970: 1_700_000_000), plannedSeconds: 600, sitSeconds: 742.5,
                  extraSeconds: 142.5, catchOffsets: [31, 118.25, 402], completed: true,
                  modeRawValue: SessionMode.box.rawValue, timing: "4,7,8,0", pauseOffsets: [60, 300.5],
                  pauseSeconds: [12, 95], pauseCauses: ["you", "interruption"], moodBefore: -2, moodAfter: 1,
                  note: "rain on the roof"),
        StoredSit(startedAt: Date(timeIntervalSince1970: 1_700_090_000), plannedSeconds: 300, sitSeconds: 188,
                  extraSeconds: 0, catchOffsets: [], completed: false, modeRawValue: SessionMode.natural.rawValue,
                  timing: "", pauseOffsets: [], pauseSeconds: [], pauseCauses: [], moodBefore: nil, moodAfter: nil,
                  note: ""),
        StoredSit(startedAt: Date(timeIntervalSince1970: 1_700_180_000), plannedSeconds: 0, sitSeconds: 1_260,
                  extraSeconds: 3, catchOffsets: [600], completed: true,
                  modeRawValue: SessionMode.cyclicSigh.rawValue, timing: "slow", pauseOffsets: [900],
                  pauseSeconds: [40], pauseCauses: ["you"], moodBefore: 3, moodAfter: -3, note: "steady"),
    ]

    private static let oldWhys: [StoredWhy] = [
        StoredWhy(writtenAt: Date(timeIntervalSince1970: 1_690_000_000), text: "To be here"),
        StoredWhy(writtenAt: Date(timeIntervalSince1970: 1_695_000_000), text: ""),
    ]

    /// Writes the fixture with the V1 models, and lets every reference to that store go. Unversioned
    /// is how 1.0 and 1.1 opened their stores, with no `VersionedSchema`.
    private static func writeOldStore(_ store: DiskStore, versioned: Bool) throws {
        try autoreleasepool {
            let container = try store.container(for: SitSchemaV1.self, versioned: versioned)
            let context = ModelContext(container)
            for old in oldSits {
                let sit = SitSchemaV1.Sit(startedAt: old.startedAt, plannedSeconds: old.plannedSeconds,
                                          modeRawValue: old.modeRawValue, timing: old.timing)
                sit.sitSeconds = old.sitSeconds
                sit.extraSeconds = old.extraSeconds
                sit.catchOffsets = old.catchOffsets
                sit.completed = old.completed
                sit.pauseOffsets = old.pauseOffsets
                sit.pauseSeconds = old.pauseSeconds
                sit.pauseCauses = old.pauseCauses
                sit.moodBefore = old.moodBefore
                sit.moodAfter = old.moodAfter
                sit.note = old.note
                context.insert(sit)
            }
            for why in oldWhys {
                context.insert(SitSchemaV1.WhyEntry(text: why.text, writtenAt: why.writtenAt))
            }
            try context.save()
        }
    }

    private static func sits(in context: ModelContext) throws -> [Sit] {
        try context.fetch(FetchDescriptor<Sit>(sortBy: [SortDescriptor(\.startedAt)]))
    }

    private static func whys(in context: ModelContext) throws -> [StoredWhy] {
        try context.fetch(FetchDescriptor<WhyEntry>(sortBy: [SortDescriptor(\.writtenAt)]))
            .map { StoredWhy(writtenAt: $0.writtenAt, text: $0.text) }
    }

    @Test func aStoreFromBeforeNotesKeepsItsSitAndRatings() throws {
        let store = try DiskStore()
        defer { store.remove() }
        try autoreleasepool {
            let container = try store.container(for: SitSchemaV0.self, versioned: false)
            let context = ModelContext(container)
            let sit = SitSchemaV0.Sit()
            sit.startedAt = Self.oldSits[0].startedAt
            sit.sitSeconds = 300
            sit.catchOffsets = [15, 42]
            sit.moodBefore = -2
            sit.moodAfter = 1
            context.insert(sit)
            try context.save()
        }

        try autoreleasepool {
            let container = try store.appContainer()
            let context = ModelContext(container)
            #expect(try SitIdentity.backfill(in: context) == 1)
            let sit = try #require(Self.sits(in: context).first)
            #expect(sit.startedAt == Self.oldSits[0].startedAt)
            #expect(sit.sitSeconds == 300)
            #expect(sit.catchOffsets == [15, 42])
            #expect(sit.moodBefore == -2 && sit.moodAfter == 1)
            #expect(sit.note.isEmpty && sit.uuid != nil)
            #expect(try Self.whys(in: context).isEmpty)
        }
    }

    @Test(arguments: [false, true])
    func anOldStoreOpensWithEverySitAndThenGivesEachItsOwnID(writtenVersioned: Bool) throws {
        let store = try DiskStore()
        defer { store.remove() }
        try Self.writeOldStore(store, versioned: writtenVersioned)

        // First launch of 1.2: the app's own opening path, then the backfill.
        let ids: [UUID] = try autoreleasepool {
            let container = try store.appContainer()
            let context = ModelContext(container)
            let migrated = try Self.sits(in: context)
            #expect(migrated.count == Self.oldSits.count)
            #expect(migrated.map(StoredSit.init) == Self.oldSits)
            #expect(migrated.allSatisfy { $0.uuid == nil })
            #expect(try Self.whys(in: context) == Self.oldWhys)

            #expect(try SitIdentity.backfill(in: context) == Self.oldSits.count)
            try context.save()
            return try Self.sits(in: context).compactMap(\.uuid)
        }
        #expect(ids.count == Self.oldSits.count)
        #expect(Set(ids).count == ids.count)

        // Next launch: the IDs were kept, and so was everything else.
        try autoreleasepool {
            let container = try store.appContainer()
            let context = ModelContext(container)
            let reopened = try Self.sits(in: context)
            #expect(reopened.map(\.uuid) == ids)
            #expect(reopened.map(StoredSit.init) == Self.oldSits)
            #expect(try Self.whys(in: context) == Self.oldWhys)
            #expect(try SitIdentity.backfill(in: context) == 0)
        }
    }

    // MARK: Identity

    @Test func backfillGivesEachMissingIDItsOwnAndKeepsTheRest() throws {
        let container = try TestStore.container(for: Sit.self)
        let context = ModelContext(container)
        let kept = UUID()
        for day in 0..<4 {
            let sit = Sit(startedAt: Date(timeIntervalSince1970: Double(day) * 86_400), plannedSeconds: 300,
                          mode: .natural, timing: nil)
            sit.uuid = day == 0 ? kept : nil
            context.insert(sit)
        }
        try context.save()

        #expect(try SitIdentity.backfill(in: context) == 3)
        let sits = try Self.sits(in: context)
        let ids = sits.compactMap(\.uuid)
        #expect(ids.count == 4)
        #expect(Set(ids).count == 4)
        #expect(sits[0].uuid == kept)

        #expect(try SitIdentity.backfill(in: context) == 0)
        #expect(try Self.sits(in: context).map(\.uuid) == ids)
    }

    @Test func aNewSitHasItsOwnID() {
        let first = Sit(startedAt: .now, plannedSeconds: 300, mode: .natural, timing: nil)
        let second = Sit(startedAt: .now, plannedSeconds: 300, mode: .natural, timing: nil)
        #expect(first.uuid != nil)
        #expect(first.uuid != second.uuid)
    }

    @Test func aRedoneSitKeepsItsID() {
        let sit = Sit(startedAt: .now, plannedSeconds: 300, mode: .box, timing: "4,4,4,4")
        let snapshot = sit.snapshot
        #expect(snapshot.uuid == sit.uuid)
        #expect(snapshot.makeSit().uuid == sit.uuid)
        #expect(snapshot.makeSit().snapshot == snapshot)
    }

    @Test func aSnapshotWithoutAnIDMakesASitWithOne() {
        let snapshot = SitSnapshot(startedAt: .now, plannedSeconds: 300, sitSeconds: 300, mode: .natural, timing: "")
        #expect(snapshot.makeSit().uuid != nil)
    }
}
