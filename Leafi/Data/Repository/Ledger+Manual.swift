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
    func addManualTransaction(cardID: String, amount: Decimal, merchant: String, category: CategoryID, date: LocalDate,
                              recurring: RecurringFrequency? = nil,
                              today: LocalDate = LocalDate(.now, calendar: .current)) throws -> String {
        let name = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard amount > 0, !name.isEmpty else { throw LedgerError.invalidManualEntry }
        let id = "manual-txn-\(UUID().uuidString)"
        context.insert(ManualTransactionRecord(transactionID: id, accountID: cardID, amount: amount, date: date.isoString,
                                               merchantName: name, categoryPrimary: category.rawValue))
        if let frequency = recurring {
            let streamID = "\(RecurringStream.manualPrefix)\(UUID().uuidString)"
            let stream = RecurringStreamRecord(streamID: streamID, accountID: cardID, merchantName: name,
                                               categoryPrimary: category.rawValue, frequency: frequency.rawValue,
                                               direction: RecurringDirection.outflow.rawValue,
                                               status: RecurringStatus.mature.rawValue, lastAmount: amount)
            stream.predictedNextDate = frequency.firstDateAfter(max(date, today), startingFrom: date).isoString
            context.insert(stream)
        }
        try context.save()
        return id
    }

    /// Bulk-imports historical transactions (including negative refunds/credits) onto any card
    /// (linked or manual) in a single save. Plaid sync never touches `ManualTransactionRecord`.
    @discardableResult
    func importManualTransactions(_ entries: [ImportedTransaction], cardID: String) throws -> Int {
        var inserted = 0
        for entry in entries {
            let name = entry.merchant.trimmingCharacters(in: .whitespacesAndNewlines)
            guard entry.amount != 0, !name.isEmpty else { continue }
            let id = "manual-txn-\(UUID().uuidString)"
            context.insert(ManualTransactionRecord(transactionID: id, accountID: cardID, amount: entry.amount,
                                                   date: entry.date.isoString, merchantName: name,
                                                   categoryPrimary: entry.category.rawValue))
            inserted += 1
        }
        if inserted > 0 { try context.save() }
        return inserted
    }

    func deleteManualRecurring(_ streamID: String) throws {
        guard streamID.hasPrefix(RecurringStream.manualPrefix) else { return }
        try context.delete(model: RecurringStreamRecord.self, where: #Predicate { $0.streamID == streamID })
        try context.delete(model: RecurringEditRecord.self, where: #Predicate { $0.streamID == streamID })
        try context.save()
    }

    /// Posts due occurrences for active manual recurring streams up through `today` and advances
    /// each stream's `predictedNextDate`. Deterministic transaction IDs guarantee idempotency.
    @discardableResult
    func materializeDueManualRecurring(through today: LocalDate) throws -> Int {
        let streams = try context.fetch(FetchDescriptor<RecurringStreamRecord>())
            .filter { $0.streamID.hasPrefix(RecurringStream.manualPrefix) }
        guard !streams.isEmpty else { return 0 }
        let hiddenIDs = Set(try context.fetch(FetchDescriptor<RecurringEditRecord>())
            .filter(\.isHidden)
            .map(\.streamID))
        var existingIDs: Set<String>?
        var created = 0
        var dirty = false

        for stream in streams {
            guard !hiddenIDs.contains(stream.streamID),
                  let nextString = stream.predictedNextDate,
                  var due = LocalDate(nextString),
                  due <= today
            else { continue }

            let frequency = RecurringFrequency(rawValue: stream.frequency) ?? .monthly
            if existingIDs == nil {
                existingIDs = Set(try context.fetch(FetchDescriptor<ManualTransactionRecord>()).map(\.transactionID))
            }

            while due <= today {
                let txID = "manual-txn-\(stream.streamID)-\(due.isoString)"
                if existingIDs?.insert(txID).inserted == true {
                    context.insert(ManualTransactionRecord(transactionID: txID, accountID: stream.accountID,
                                                           amount: stream.lastAmount, date: due.isoString,
                                                           merchantName: stream.merchantName,
                                                           categoryPrimary: stream.categoryPrimary))
                    created += 1
                    dirty = true
                }
                let next = frequency.nextDate(after: due)
                guard next > due else { break }
                due = next
            }
            if stream.predictedNextDate != due.isoString {
                stream.predictedNextDate = due.isoString
                dirty = true
            }
        }
        if dirty { try context.save() }
        return created
    }

    func deleteManualTransaction(_ id: String) throws {
        try context.delete(model: ManualTransactionRecord.self, where: #Predicate { $0.transactionID == id })
        try context.delete(model: TransactionEditRecord.self, where: #Predicate { $0.transactionID == id })
        try context.save()
    }

    /// Removes a manual card, every expense entered on it, and any manual recurring schedules on it.
    func removeManualCard(_ cardID: String) throws {
        let ids = try context.fetch(FetchDescriptor<ManualTransactionRecord>(predicate: #Predicate { $0.accountID == cardID })).map(\.transactionID)
        if !ids.isEmpty {
            try context.delete(model: TransactionEditRecord.self, where: #Predicate { ids.contains($0.transactionID) })
        }
        let streamIDs = try context.fetch(FetchDescriptor<RecurringStreamRecord>(predicate: #Predicate { $0.accountID == cardID }))
            .map(\.streamID)
            .filter { $0.hasPrefix(RecurringStream.manualPrefix) }
        if !streamIDs.isEmpty {
            try context.delete(model: RecurringEditRecord.self, where: #Predicate { streamIDs.contains($0.streamID) })
            try context.delete(model: RecurringStreamRecord.self, where: #Predicate { streamIDs.contains($0.streamID) })
        }
        try context.delete(model: ManualTransactionRecord.self, where: #Predicate { $0.accountID == cardID })
        try context.delete(model: ManualCardRecord.self, where: #Predicate { $0.cardID == cardID })
        try context.save()
    }
}
