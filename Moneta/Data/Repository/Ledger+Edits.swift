import Foundation
import SwiftData

enum LedgerError: Error, Equatable {
    case budgetExists
    case budgetNotFound
    case invalidManualEntry
}

/// Saves the user's edits. Only user records are written, never synced Plaid records (E-12).
extension Ledger {
    static let noteLimit = 280

    // MARK: Transactions (T-2, T-5, T-6)

    func setCategory(_ category: CategoryID?, forTransaction id: String) throws {
        try edit(for: id).categoryOverride = category?.rawValue
        try context.save()
    }

    func setExcluded(_ excluded: Bool, forTransaction id: String) throws {
        try edit(for: id).isExcluded = excluded
        try context.save()
    }

    func setNote(_ note: String?, forTransaction id: String) throws {
        let trimmed = (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        try edit(for: id).note = trimmed.isEmpty ? nil : String(trimmed.prefix(Self.noteLimit))
        try context.save()
    }

    // MARK: Cards (CL-1 to CL-3)

    func setCardColor(_ hex: String?, for accountID: String) throws {
        try settings(for: accountID).colorHex = hex
        try context.save()
    }

    func setNickname(_ nickname: String?, for accountID: String) throws {
        let trimmed = (nickname ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        try settings(for: accountID).nickname = trimmed.isEmpty ? nil : trimmed
        try context.save()
    }

    func setCountsTowardBudgets(_ counts: Bool, for accountID: String) throws {
        try settings(for: accountID).countsTowardBudgets = counts
        try context.save()
    }

    /// Like a recently used card: the card just opened goes to the front of the Wallet stack
    /// (the last one drawn). Uses the card's saved sort order, which backups already carry.
    func bringToFront(_ cardID: String) throws {
        let cards = try cards()
        guard cards.last?.id != cardID, cards.contains(where: { $0.id == cardID }) else { return }
        try settings(for: cardID).sortOrder = (cards.map(\.sortOrder).max() ?? 0) + 1
        try context.save()
    }

    // MARK: Budgets (BU-4, BD-3, BD-5)

    func createBudget(_ category: CategoryID, amount: Decimal, mode: RolloverMode, startingIn month: MonthKey) throws {
        guard try budget(category) == nil else { throw LedgerError.budgetExists }
        let record = BudgetRecord(category: category.rawValue, startMonth: month.id)
        context.insert(record)
        record.changes.append(BudgetChangeRecord(month: month.id, amount: amount, mode: mode.rawValue))
        try context.save()
    }

    /// Changes the amount and/or mode from `month` onward; earlier months keep their values.
    func updateBudget(_ category: CategoryID, amount: Decimal? = nil, mode: RolloverMode? = nil, from month: MonthKey) throws {
        guard let record = try budget(category) else { throw LedgerError.budgetNotFound }
        let change = record.changes.first { $0.month == month.id } ?? {
            let new = BudgetChangeRecord(month: month.id, amount: nil, mode: nil)
            record.changes.append(new)
            return new
        }()
        if let amount { change.amount = amount }
        if let mode { change.mode = mode.rawValue }
        try context.save()
    }

    func deleteBudget(_ category: CategoryID) throws {
        guard let record = try budget(category) else { throw LedgerError.budgetNotFound }
        context.delete(record)
        try context.save()
    }

    // MARK: Recurring (R-6, R-7, BR-10)

    func setStreamKind(_ kind: RecurringKind?, for streamID: String) throws {
        try streamEdit(for: streamID).kindOverride = kind?.rawValue
        try context.save()
    }

    func setStreamHidden(_ hidden: Bool, for streamID: String) throws {
        try streamEdit(for: streamID).isHidden = hidden
        try context.save()
    }

    func setStreamTracked(_ tracked: Bool, for streamID: String) throws {
        try streamEdit(for: streamID).isTracked = tracked
        try context.save()
    }

    // MARK: Upserts

    private func edit(for id: String) throws -> TransactionEditRecord {
        try existing(TransactionEditRecord.self, #Predicate { $0.transactionID == id })
            ?? insert(TransactionEditRecord(transactionID: id))
    }

    private func settings(for id: String) throws -> CardSettingsRecord {
        try existing(CardSettingsRecord.self, #Predicate { $0.accountID == id })
            ?? insert(CardSettingsRecord(accountID: id))
    }

    private func streamEdit(for id: String) throws -> RecurringEditRecord {
        try existing(RecurringEditRecord.self, #Predicate { $0.streamID == id })
            ?? insert(RecurringEditRecord(streamID: id))
    }

    private func budget(_ category: CategoryID) throws -> BudgetRecord? {
        let raw = category.rawValue
        return try existing(BudgetRecord.self, #Predicate { $0.category == raw })
    }

    private func existing<M: PersistentModel>(_ type: M.Type, _ predicate: Predicate<M>) throws -> M? {
        var descriptor = FetchDescriptor<M>(predicate: predicate)
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func insert<M: PersistentModel>(_ model: M) -> M {
        context.insert(model)
        return model
    }
}
