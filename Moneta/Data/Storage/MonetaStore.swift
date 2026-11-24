import Foundation
import SwiftData

// The app always uses the latest schema version's models through these names.
typealias PlaidItemRecord = SchemaV2.PlaidItemRecord
typealias AccountRecord = SchemaV2.AccountRecord
typealias TransactionRecord = SchemaV2.TransactionRecord
typealias RecurringStreamRecord = SchemaV2.RecurringStreamRecord
typealias CardSettingsRecord = SchemaV2.CardSettingsRecord
typealias TransactionEditRecord = SchemaV2.TransactionEditRecord
typealias BudgetRecord = SchemaV2.BudgetRecord
typealias BudgetChangeRecord = SchemaV2.BudgetChangeRecord
typealias RecurringEditRecord = SchemaV2.RecurringEditRecord

/// Ordered list of schema versions and how to move between them (E-10).
enum MonetaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV2.self] }
    static var stages: [MigrationStage] { [] }
}

/// Creates model containers for the current schema.
enum MonetaStore {
    static var currentSchema: Schema { Schema(versionedSchema: SchemaV2.self) }

    static func container(at url: URL) throws -> ModelContainer {
        let config = ModelConfiguration(schema: currentSchema, url: url)
        return try ModelContainer(for: currentSchema, migrationPlan: MonetaMigrationPlan.self, configurations: config)
    }

    static func inMemory() throws -> ModelContainer {
        let config = ModelConfiguration(schema: currentSchema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: currentSchema, migrationPlan: MonetaMigrationPlan.self, configurations: config)
    }

    /// Removes a store file and its SQLite side files.
    static func deleteFiles(at url: URL) {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path() + suffix))
        }
    }
}
