import Foundation
import SwiftData

/// Manual cards and expenses (no bank link). These are user records; sync never touches them.
extension Ledger {
    @discardableResult
    func addManualCard(name: String, mask: String?, colorHex: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LedgerError.invalidManualEntry }
        let digits = mask?.filter(\.isNumber)
        let id = "manual-card-\(UUID().uuidString)"
        context.insert(ManualCardRecord(cardID: id, name: trimmed, mask: (digits?.isEmpty ?? true) ? nil : String(digits!.suffix(4)), colorHex: colorHex))
        try context.save()
        return id
    }

    @discardableResult
    func addManualTransaction(cardID: String, amount: Decimal, merchant: String, category: CategoryID, date: LocalDate) throws -> String {
        let name = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard amount > 0, !name.isEmpty else { throw LedgerError.invalidManualEntry }
        let id = "manual-txn-\(UUID().uuidString)"
        context.insert(ManualTransactionRecord(transactionID: id, accountID: cardID, amount: amount, date: date.isoString,
                                               merchantName: name, categoryPrimary: category.rawValue))
        try context.save()
        return id
    }

    func deleteManualTransaction(_ id: String) throws {
        try context.delete(model: ManualTransactionRecord.self, where: #Predicate { $0.transactionID == id })
        try context.delete(model: TransactionEditRecord.self, where: #Predicate { $0.transactionID == id })
        try context.save()
    }

    /// Removes a manual card and every expense entered on it.
    func removeManualCard(_ cardID: String) throws {
        let ids = try context.fetch(FetchDescriptor<ManualTransactionRecord>(predicate: #Predicate { $0.accountID == cardID })).map(\.transactionID)
        for id in ids { try context.delete(model: TransactionEditRecord.self, where: #Predicate { $0.transactionID == id }) }
        try context.delete(model: ManualTransactionRecord.self, where: #Predicate { $0.accountID == cardID })
        try context.delete(model: ManualCardRecord.self, where: #Predicate { $0.cardID == cardID })
        try context.save()
    }
}
