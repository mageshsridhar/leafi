import Foundation
import SwiftData

// The app always uses the latest schema version's models through these names.
typealias PlaidItemRecord = SchemaV3.PlaidItemRecord
typealias AccountRecord = SchemaV3.AccountRecord
typealias TransactionRecord = SchemaV3.TransactionRecord
typealias RecurringStreamRecord = SchemaV3.RecurringStreamRecord
typealias CardSettingsRecord = SchemaV3.CardSettingsRecord
typealias TransactionEditRecord = SchemaV3.TransactionEditRecord
typealias BudgetRecord = SchemaV3.BudgetRecord
typealias BudgetChangeRecord = SchemaV3.BudgetChangeRecord
typealias RecurringEditRecord = SchemaV3.RecurringEditRecord
typealias ManualCardRecord = SchemaV3.ManualCardRecord
typealias ManualTransactionRecord = SchemaV3.ManualTransactionRecord

/// Ordered list of schema versions and how to move between them (E-10).
enum LeafiMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV3.self] }
    static var stages: [MigrationStage] { [] }
}

/// Creates model containers for the current schema.
enum LeafiStore {
    static var currentSchema: Schema { Schema(versionedSchema: SchemaV3.self) }

    static func container(at url: URL) throws -> ModelContainer {
        let config = ModelConfiguration(schema: currentSchema, url: url)
        return try ModelContainer(for: currentSchema, migrationPlan: LeafiMigrationPlan.self, configurations: config)
    }

    static func inMemory() throws -> ModelContainer {
        let config = ModelConfiguration(schema: currentSchema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: currentSchema, migrationPlan: LeafiMigrationPlan.self, configurations: config)
    }

    /// Removes a store file and its SQLite side files.
    static func deleteFiles(at url: URL) {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(at: URL(filePath: CompleteFileProtection.fileSystemPath(url) + suffix))
        }
    }
}
