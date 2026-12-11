import Foundation
import SwiftData

// The app always uses the latest schema version's models through these names.
typealias PlaidItemRecord = SchemaV4.PlaidItemRecord
typealias AccountRecord = SchemaV4.AccountRecord
typealias TransactionRecord = SchemaV4.TransactionRecord
typealias RecurringStreamRecord = SchemaV4.RecurringStreamRecord
typealias CardSettingsRecord = SchemaV4.CardSettingsRecord
typealias TransactionEditRecord = SchemaV4.TransactionEditRecord
typealias BudgetRecord = SchemaV4.BudgetRecord
typealias BudgetChangeRecord = SchemaV4.BudgetChangeRecord
typealias RecurringEditRecord = SchemaV4.RecurringEditRecord
typealias ManualCardRecord = SchemaV4.ManualCardRecord
typealias ManualTransactionRecord = SchemaV4.ManualTransactionRecord

/// Ordered list of schema versions and how to move between them (E-10).
enum LeafiMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV4.self] }
    static var stages: [MigrationStage] { [] }
}

/// Creates model containers for the current schema.
enum LeafiStore {
    static let currentSchema = Schema(versionedSchema: SchemaV4.self)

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
