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
        let payload = try collect()
        let rounds = iterations
        return try await Task.detached {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let json = try encoder.encode(payload)
            return try BackupCodec.seal(json, password: password, iterations: rounds)
        }.value
    }

    /// B-3: a wrong password or bad file throws before anything is changed.
    func restore(_ file: Data, password: String) async throws {
        let payload = try await Task.detached {
            let json = try BackupCodec.open(file, password: password)
            return try JSONDecoder().decode(BackupPayload.self, from: json)
        }.value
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
            preferences: .init(requireFaceID: settings.requireFaceID, backgroundRefresh: settings.backgroundRefresh,
                               theme: settings.theme.rawValue, colorblindCharts: settings.accessibleCharts,
                               smartAlerts: settings.smartAlerts),
            manualCards: try context.fetch(FetchDescriptor<ManualCardRecord>()).map {
                .init(cardID: $0.cardID, name: $0.name, mask: $0.mask, colorHex: $0.colorHex, sortOrder: $0.sortOrder)
            },
            manualTransactions: try context.fetch(FetchDescriptor<ManualTransactionRecord>()).map {
                .init(transactionID: $0.transactionID, accountID: $0.accountID, amount: $0.amount, date: $0.date,
                      merchantName: $0.merchantName, categoryPrimary: $0.categoryPrimary)
            },
            manualRecurring: try context.fetch(FetchDescriptor<RecurringStreamRecord>())
                .filter { $0.streamID.hasPrefix(RecurringStream.manualPrefix) }
                .map {
                    .init(streamID: $0.streamID, accountID: $0.accountID, merchantName: $0.merchantName,
                          categoryPrimary: $0.categoryPrimary, frequency: $0.frequency,
                          lastAmount: $0.lastAmount, predictedNextDate: $0.predictedNextDate)
                })
    }

    /// Replaces all user records. Synced Plaid data is untouched; edits re-attach by Plaid ID (B-4).
    private func replaceUserData(with p: BackupPayload) throws {
        // Batch-delete relationship-free tables directly in SQLite (no full-table faulting);
        // delete BudgetRecord element-wise so the budget → changes cascade is honored.
        try context.delete(model: CardSettingsRecord.self)
        try context.delete(model: TransactionEditRecord.self)
        try context.fetch(FetchDescriptor<BudgetRecord>()).forEach(context.delete)
        try context.delete(model: RecurringEditRecord.self)
        try context.delete(model: ManualCardRecord.self)
        try context.delete(model: ManualTransactionRecord.self)
        for stream in try context.fetch(FetchDescriptor<RecurringStreamRecord>()) where stream.streamID.hasPrefix(RecurringStream.manualPrefix) {
            context.delete(stream)
        }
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
        for m in p.manualRecurring ?? [] {
            let r = RecurringStreamRecord(streamID: m.streamID, accountID: m.accountID, merchantName: m.merchantName,
                                          categoryPrimary: m.categoryPrimary, frequency: m.frequency,
                                          direction: RecurringDirection.outflow.rawValue,
                                          status: RecurringStatus.mature.rawValue, lastAmount: m.lastAmount)
            r.predictedNextDate = m.predictedNextDate
            context.insert(r)
        }
        settings.requireFaceID = p.preferences.requireFaceID
        settings.backgroundRefresh = p.preferences.backgroundRefresh
        settings.theme = AppTheme(rawValue: p.preferences.theme) ?? .system
        if let colorblindCharts = p.preferences.colorblindCharts { settings.accessibleCharts = colorblindCharts }
        if let smartAlerts = p.preferences.smartAlerts { settings.smartAlerts = smartAlerts }
        try context.save()
    }
}
