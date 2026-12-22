import Foundation
import SwiftData

/// The unversioned store that recorded moods before notes and WhyEntry existed. Frozen.
enum SitSchemaV0: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(0, 0, 0) }
    static var models: [any PersistentModel.Type] { [Sit.self] }

    @Model
    final class Sit {
        var startedAt: Date = Date.distantPast
        var plannedSeconds: Double = 0
        var sitSeconds: Double = 0
        var extraSeconds: Double = 0
        var catchOffsets: [Double] = []
        var completed: Bool = false
        var modeRawValue: String = SessionMode.cyclicSigh.rawValue
        var timing: String = ""
        var pauseOffsets: [Double] = []
        var pauseSeconds: [Double] = []
        var pauseCauses: [String] = []
        var moodBefore: Int?
        var moodAfter: Int?

        init() {}
    }
}

/// The store's model as it was before sits had their own ID (1.0 and 1.1). Frozen: never change
/// these copies, or SwiftData no longer recognises the stores they describe. Each later version
/// gets its own schema and a stage in `SitMigrationPlan`.
///
/// CloudKit only takes added fields, never renamed, retyped or removed ones, so every stage is
/// lightweight.
enum SitSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Sit.self, WhyEntry.self] }

    @Model
    final class Sit {
        var startedAt: Date = Date.distantPast
        var plannedSeconds: Double = 0
        var sitSeconds: Double = 0
        var extraSeconds: Double = 0
        var catchOffsets: [Double] = []
        var completed: Bool = false
        var modeRawValue: String = SessionMode.cyclicSigh.rawValue
        var timing: String = ""
        var pauseOffsets: [Double] = []
        var pauseSeconds: [Double] = []
        var pauseCauses: [String] = []
        var moodBefore: Int?
        var moodAfter: Int?
        var note: String = ""

        init(startedAt: Date, plannedSeconds: Double, modeRawValue: String, timing: String) {
            self.startedAt = startedAt
            self.plannedSeconds = plannedSeconds
            self.modeRawValue = modeRawValue
            self.timing = timing
        }
    }

    @Model
    final class WhyEntry {
        var writtenAt: Date = Date.distantPast
        var text: String = ""

        init(text: String, writtenAt: Date) {
            self.text = text
            self.writtenAt = writtenAt
        }
    }
}

/// Sits gain `uuid`, their own lasting ID (1.2). The live `Sit` and `WhyEntry`.
enum SitSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [Sit.self, WhyEntry.self] }
}

/// How an older store reaches today's model. `SitStore.open()` opens with it.
enum SitMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SitSchemaV0.self, SitSchemaV1.self, SitSchemaV2.self] }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SitSchemaV0.self, toVersion: SitSchemaV1.self),
            .lightweight(fromVersion: SitSchemaV1.self, toVersion: SitSchemaV2.self)
        ]
    }
}

/// Gives each sit its own lasting ID.
enum SitIdentity {
    /// Gives every sit without a `uuid` a new one of its own, and saves. Sits that have one keep
    /// it, so running it again changes nothing. Returns how many sits it filled in.
    @discardableResult
    static func backfill(in context: ModelContext) throws -> Int {
        let missing = try context.fetch(FetchDescriptor<Sit>(predicate: #Predicate { $0.uuid == nil }))
        guard !missing.isEmpty else { return 0 }
        for sit in missing {
            sit.uuid = UUID()
        }
        try context.save()
        return missing.count
    }
}
