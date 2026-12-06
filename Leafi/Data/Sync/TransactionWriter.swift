import Foundation
import SwiftData

/// Writes Plaid records into the store. Never touches user records except to carry an edit
/// from a pending transaction over to the posted one that replaces it (E-12).
@MainActor
struct TransactionWriter {
    let context: ModelContext

    func upsert(_ a: PlaidAccount, itemID: String) {
        let record = AccountRecord(accountID: a.accountId, itemID: itemID, name: a.name, mask: a.mask, type: a.type)
        record.officialName = a.officialName
        record.subtype = a.subtype
        context.insert(record) // unique accountID → updates the existing record
    }

    func upsert(_ t: PlaidTransaction) throws {
        if let pendingID = t.pendingTransactionId {
            try carryEdit(from: pendingID, to: t.transactionId)
            try remove(pendingID)
        }
        let r = TransactionRecord(transactionID: t.transactionId, accountID: t.accountId, amount: t.amount, date: t.date,
                                  merchantName: t.displayName, categoryPrimary: t.personalFinanceCategory?.primary ?? CategoryID.other.rawValue)
        r.authorizedDate = t.authorizedDate
        r.datetime = t.datetime
        r.authorizedDatetime = t.authorizedDatetime
        r.categoryDetailed = t.personalFinanceCategory?.detailed
        r.isPending = t.pending
        r.pendingTransactionID = t.pendingTransactionId
        r.logoURL = t.logoUrl
        r.city = t.location?.city
        r.region = t.location?.region
        context.insert(r) // unique transactionID → updates the existing record
    }

    func remove(_ id: String) throws {
        try context.delete(model: TransactionRecord.self, where: #Predicate { $0.transactionID == id })
    }

    private func carryEdit(from pendingID: String, to postedID: String) throws {
        let existing = try context.fetch(FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { $0.transactionID == postedID }))
        guard existing.isEmpty,
              let pending = try context.fetch(FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { $0.transactionID == pendingID })).first
        else { return }
        context.insert(TransactionEditRecord(transactionID: postedID, categoryOverride: pending.categoryOverride,
                                             isExcluded: pending.isExcluded, note: pending.note))
        context.delete(pending)
    }
}
