import Foundation
import SwiftData

// The app always uses the latest schema version's models through these names.
typealias PlaidItemRecord = SchemaV1.PlaidItemRecord
typealias AccountRecord = SchemaV1.AccountRecord
typealias TransactionRecord = SchemaV1.TransactionRecord
typealias RecurringStreamRecord = SchemaV1.RecurringStreamRecord
typealias CardSettingsRecord = SchemaV1.CardSettingsRecord
typealias TransactionEditRecord = SchemaV1.TransactionEditRecord
typealias BudgetRecord = SchemaV1.BudgetRecord
typealias BudgetChangeRecord = SchemaV1.BudgetChangeRecord
typealias RecurringEditRecord = SchemaV1.RecurringEditRecord

/// Ordered list of schema versions and how to move between them (E-10).
enum MonetaMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// Creates model containers for the current schema.
enum MonetaStore {
    static var currentSchema: Schema { Schema(versionedSchema: SchemaV1.self) }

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
