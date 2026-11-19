import Foundation
import SwiftData
@testable import Meditaring

/// A fresh store for one test: in memory, named apart from every other test's, and kept away
/// from iCloud. Left to `.automatic`, the app's iCloud entitlement switches on CloudKit mirroring
/// even for an in-memory store, and its setup, still running in the background when a test lets
/// its store go, crashes the test host ("No eligible connection available").
enum TestStore {
    static func container(for types: any PersistentModel.Type...) throws -> ModelContainer {
        let schema = Schema(types)
        let configuration = ModelConfiguration(UUID().uuidString, schema: schema, isStoredInMemoryOnly: true,
                                               cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: configuration)
    }
}

/// A store on disk, at a URL of the test's choosing, and kept away from iCloud, for tests that
/// close a store and open it again, as an app update does.
struct DiskStore {
    let directory: URL
    var url: URL { directory.appending(path: "Sits.store") }

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: "DiskStore-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// The store as one schema version saw it, without migrating: for writing an older store.
    /// `versioned: false` opens it as 1.0 and 1.1 did, with a plain schema of the version's models.
    func container(for version: any VersionedSchema.Type, versioned: Bool = true) throws -> ModelContainer {
        let schema = versioned ? Schema(versionedSchema: version) : Schema(version.models)
        return try ModelContainer(for: schema, configurations: configuration(schema))
    }

    /// The store as the app opens it: today's schema, reached through the app's migration plan.
    func appContainer() throws -> ModelContainer {
        let schema = SitStore.schema
        return try ModelContainer(for: schema, migrationPlan: SitMigrationPlan.self,
                                  configurations: configuration(schema))
    }

    private func configuration(_ schema: Schema) -> ModelConfiguration {
        ModelConfiguration(schema: schema, url: url, allowsSave: true, cloudKitDatabase: .none)
    }

    /// Removes the store and its sidecars. Only once every container on it has gone.
    func remove() {
        try? FileManager.default.removeItem(at: directory)
    }
}
