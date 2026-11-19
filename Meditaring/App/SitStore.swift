import Foundation
import os
import SwiftData

/// Opens the sit store, mirrored to the meditator's private iCloud database so a lost or
/// replaced phone keeps every ring. Sits saved before sync was turned on are uploaded too.
enum SitStore {
    /// The CloudKit container from the Info.plist. Nil in the dev variant, whose sample history
    /// must stay on the device.
    static var cloudKitContainer: String? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "MeditaringCloudKitContainer") as? String
        return raw.flatMap { $0.isEmpty || $0.hasPrefix("$(") ? nil : $0 }
    }

    /// Whether this launch opened the store with iCloud sync.
    nonisolated(unsafe) private(set) static var syncing = false

    private static let log = Logger(subsystem: "com.sglavoie.meditaring", category: "store")

    /// Today's model. Stores from earlier versions reach it through `SitMigrationPlan`.
    static var schema: Schema { Schema(versionedSchema: SitSchemaV2.self) }

    static func open() throws -> ModelContainer {
        let schema = Self.schema
        if let id = cloudKitContainer {
            do {
                let container = try ModelContainer(
                    for: schema, migrationPlan: SitMigrationPlan.self,
                    configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .private(id)))
                syncing = true
                return container
            } catch {
                // Missing entitlements (an unsigned build) land here. The same local store opens
                // below, so no sit is lost; it uploads once a signed build opens it.
                log.error("iCloud sync unavailable, keeping sits on this phone: \(error)")
            }
        }
        return try ModelContainer(
            for: schema, migrationPlan: SitMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    }

    /// Whether an iCloud account is signed in on this phone.
    static var hasAccount: Bool {
        FileManager.default.ubiquityIdentityToken != nil
    }
}
