import Foundation
import SwiftData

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
