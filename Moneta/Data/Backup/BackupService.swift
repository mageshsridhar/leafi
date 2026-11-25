import Foundation
import SwiftData

/// Creates and restores encrypted backups (B-1 to B-4). Key derivation and encryption run off
/// the main thread (E-14).
@MainActor
struct BackupService {
    let context: ModelContext
    let settings: AppSettings
    var iterations = BackupCodec.defaultIterations

    func makeBackup(password: String) async throws -> Data {
        let json = try payloadJSON()
        let rounds = iterations
        return try await Task.detached { try BackupCodec.seal(json, password: password, iterations: rounds) }.value
    }

    /// B-3: a wrong password or bad file throws before anything is changed.
    func restore(_ file: Data, password: String) async throws {
        let json = try await Task.detached { try BackupCodec.open(file, password: password) }.value
        let payload = try JSONDecoder().decode(BackupPayload.self, from: json)
        try replaceUserData(with: payload)
    }

    func payloadJSON() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(collect())
    }

    private func collect() throws -> BackupPayload {
        BackupPayload(
            cards: try context.fetch(FetchDescriptor<CardSettingsRecord>()).map {
                .init(accountID: $0.accountID, colorHex: $0.colorHex, nickname: $0.nickname, countsTowardBudgets: $0.countsTowardBudgets, sortOrder: $0.sortOrder)
            },
            transactionEdits: try context.fetch(FetchDescriptor<TransactionEditRecord>()).map {
                .init(transactionID: $0.transactionID, categoryOverride: $0.categoryOverride, isExcluded: $0.isExcluded, note: $0.note)
            },
            budgets: try context.fetch(FetchDescriptor<BudgetRecord>()).map { b in
                .init(category: b.category, startMonth: b.startMonth, changes: b.changes.map { .init(month: $0.month, amount: $0.amount, mode: $0.mode) })
            },
            recurringEdits: try context.fetch(FetchDescriptor<RecurringEditRecord>()).map {
                .init(streamID: $0.streamID, kindOverride: $0.kindOverride, isHidden: $0.isHidden, isTracked: $0.isTracked)
            },
            preferences: .init(requireFaceID: settings.requireFaceID, backgroundRefresh: settings.backgroundRefresh, theme: settings.theme.rawValue),
            manualCards: try context.fetch(FetchDescriptor<ManualCardRecord>()).map {
                .init(cardID: $0.cardID, name: $0.name, mask: $0.mask, colorHex: $0.colorHex, sortOrder: $0.sortOrder)
            },
            manualTransactions: try context.fetch(FetchDescriptor<ManualTransactionRecord>()).map {
                .init(transactionID: $0.transactionID, accountID: $0.accountID, amount: $0.amount, date: $0.date,
                      merchantName: $0.merchantName, categoryPrimary: $0.categoryPrimary)
            })
    }

    /// Replaces all user records. Synced Plaid data is untouched; edits re-attach by Plaid ID (B-4).
    private func replaceUserData(with p: BackupPayload) throws {
        // Delete one by one (not batch) so the budget → changes cascade is honored.
        try context.fetch(FetchDescriptor<CardSettingsRecord>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<TransactionEditRecord>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<BudgetRecord>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<RecurringEditRecord>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<ManualCardRecord>()).forEach(context.delete)
        try context.fetch(FetchDescriptor<ManualTransactionRecord>()).forEach(context.delete)
        try context.save()
        for c in p.cards {
            let r = CardSettingsRecord(accountID: c.accountID, colorHex: c.colorHex, nickname: c.nickname, countsTowardBudgets: c.countsTowardBudgets)
            r.sortOrder = c.sortOrder
            context.insert(r)
        }
        for e in p.transactionEdits {
            context.insert(TransactionEditRecord(transactionID: e.transactionID, categoryOverride: e.categoryOverride, isExcluded: e.isExcluded, note: e.note))
        }
        for b in p.budgets {
            let record = BudgetRecord(category: b.category, startMonth: b.startMonth)
            context.insert(record)
            for c in b.changes { record.changes.append(BudgetChangeRecord(month: c.month, amount: c.amount, mode: c.mode)) }
        }
        for e in p.recurringEdits {
            context.insert(RecurringEditRecord(streamID: e.streamID, kindOverride: e.kindOverride, isHidden: e.isHidden, isTracked: e.isTracked))
        }
        for m in p.manualCards ?? [] {
            let r = ManualCardRecord(cardID: m.cardID, name: m.name, mask: m.mask, colorHex: m.colorHex)
            r.sortOrder = m.sortOrder
            context.insert(r)
        }
        for m in p.manualTransactions ?? [] {
            context.insert(ManualTransactionRecord(transactionID: m.transactionID, accountID: m.accountID, amount: m.amount, date: m.date,
                                                   merchantName: m.merchantName, categoryPrimary: m.categoryPrimary))
        }
        settings.requireFaceID = p.preferences.requireFaceID
        settings.backgroundRefresh = p.preferences.backgroundRefresh
        settings.theme = AppTheme(rawValue: p.preferences.theme) ?? .system
        try context.save()
    }
}
