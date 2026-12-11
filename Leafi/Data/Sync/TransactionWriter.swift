import Foundation
import SwiftData

/// Writes Plaid records into the store. Never touches user records except to carry an edit
/// from a pending transaction over to the posted one that replaces it (E-12).
@MainActor
struct TransactionWriter {
    let context: ModelContext

    /// Applies all pages for one bank in batched queries (1 edit lookup + 1 batch delete + deduplicated account upserts).
    /// Returns true if any accounts, transactions, or removals were applied.
    @discardableResult
    func apply(_ pages: [TransactionsSyncPage], itemID: String) throws -> Bool {
        var latestAccounts: [String: PlaidAccount] = [:]
        var postedWithPending: [(pendingID: String, postedID: String)] = []
        var deleteIDs: Set<String> = []
        var totalMutations = 0

        for page in pages {
            for account in page.accounts {
                latestAccounts[account.accountId] = account
            }
            for t in page.added {
                totalMutations += 1
                if let pendingID = t.pendingTransactionId {
                    postedWithPending.append((pendingID, t.transactionId))
                    deleteIDs.insert(pendingID)
                }
            }
            for t in page.modified {
                totalMutations += 1
                if let pendingID = t.pendingTransactionId {
                    postedWithPending.append((pendingID, t.transactionId))
                    deleteIDs.insert(pendingID)
                }
            }
            for id in page.removedIDs {
                totalMutations += 1
                deleteIDs.insert(id)
            }
        }

        for account in latestAccounts.values {
            upsert(account, itemID: itemID)
        }

        // Batch-fetch all TransactionEditRecords for pending/posted IDs in one SQLite query.
        if !postedWithPending.isEmpty {
            var lookupIDs: Set<String> = []
            lookupIDs.reserveCapacity(postedWithPending.count * 2)
            for pair in postedWithPending {
                lookupIDs.insert(pair.pendingID)
                lookupIDs.insert(pair.postedID)
            }
            let idsArray = Array(lookupIDs)
            let fetchedEdits = try context.fetch(FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { idsArray.contains($0.transactionID) }))
            var editsByID: [String: TransactionEditRecord] = [:]
            editsByID.reserveCapacity(fetchedEdits.count)
            for e in fetchedEdits { editsByID[e.transactionID] = e }

            for pair in postedWithPending {
                guard editsByID[pair.postedID] == nil, let pending = editsByID[pair.pendingID] else { continue }
                let moved = TransactionEditRecord(transactionID: pair.postedID, categoryOverride: pending.categoryOverride,
                                                  isExcluded: pending.isExcluded, note: pending.note)
                context.insert(moved)
                context.delete(pending)
                editsByID[pair.postedID] = moved
                editsByID[pair.pendingID] = nil
            }
        }

        // One batched DELETE for all replaced pending IDs and Plaid-removed IDs.
        if !deleteIDs.isEmpty {
            let idsToDelete = Array(deleteIDs)
            try context.delete(model: TransactionRecord.self, where: #Predicate { idsToDelete.contains($0.transactionID) })
        }

        for page in pages {
            for t in page.added { insertTransactionRecord(t) }
            for t in page.modified { insertTransactionRecord(t) }
        }

        return totalMutations > 0 || !latestAccounts.isEmpty
    }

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
        insertTransactionRecord(t)
    }

    private func insertTransactionRecord(_ t: PlaidTransaction) {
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
        var existingDesc = FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { $0.transactionID == postedID })
        existingDesc.fetchLimit = 1
        let existing = try context.fetch(existingDesc)
        var pendingDesc = FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { $0.transactionID == pendingID })
        pendingDesc.fetchLimit = 1
        guard existing.isEmpty, let pending = try context.fetch(pendingDesc).first else { return }
        context.insert(TransactionEditRecord(transactionID: postedID, categoryOverride: pending.categoryOverride,
                                             isExcluded: pending.isExcluded, note: pending.note))
        context.delete(pending)
    }
}
