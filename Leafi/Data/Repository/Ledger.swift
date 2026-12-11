import Foundation
import SwiftData

/// Reads stored data as domain values, with the user's edits applied over Plaid's data (E-12).
@MainActor
struct Ledger {
    let context: ModelContext

    func transactions() throws -> [CardTransaction] {
        let edits = try byKey(TransactionEditRecord.self, \.transactionID)
        return try context.fetch(FetchDescriptor<TransactionRecord>()).compactMap { r in
            guard let date = LocalDate(r.date) else { return nil }
            let edit = edits[r.transactionID]
            return CardTransaction(
                id: r.transactionID, accountID: r.accountID, amount: r.amount, date: date,
                authorizedDate: r.authorizedDate.flatMap(LocalDate.init), merchantName: r.merchantName,
                category: CategoryID(rawValue: edit?.categoryOverride ?? r.categoryPrimary),
                isPending: r.isPending, isExcludedFromBudgets: edit?.isExcluded ?? false, note: edit?.note,
                logoURL: r.logoURL.flatMap(URL.init(string:)),
                time: TransactionDateLine.parse(r.authorizedDatetime ?? r.datetime))
        } + manualTransactions(edits: edits)
    }

    private func manualTransactions(edits: [String: TransactionEditRecord]) throws -> [CardTransaction] {
        try context.fetch(FetchDescriptor<ManualTransactionRecord>()).compactMap { r in
            guard let date = LocalDate(r.date) else { return nil }
            let edit = edits[r.transactionID]
            var t = CardTransaction(id: r.transactionID, accountID: r.accountID, amount: r.amount, date: date,
                                    merchantName: r.merchantName, category: CategoryID(rawValue: edit?.categoryOverride ?? r.categoryPrimary),
                                    isExcludedFromBudgets: edit?.isExcluded ?? false, note: edit?.note)
            t.isManual = true
            return t
        }
    }

    func cards() throws -> [Card] {
        let items = try byKey(PlaidItemRecord.self, \.itemID)
        let settings = try byKey(CardSettingsRecord.self, \.accountID)
        return try (context.fetch(FetchDescriptor<AccountRecord>()).map { a in
            let item = items[a.itemID], s = settings[a.accountID]
            return Card(id: a.accountID, itemID: a.itemID, name: s?.nickname ?? a.name,
                        bankName: item?.institutionName ?? "", mask: a.mask,
                        colorHex: s?.colorHex ?? item?.primaryColorHex ?? CardColor.fallback(for: a.accountID),
                        countsTowardBudgets: s?.countsTowardBudgets ?? true,
                        needsAttention: item?.needsAttention ?? false, sortOrder: s?.sortOrder ?? 0)
        } + context.fetch(FetchDescriptor<ManualCardRecord>()).map { m in
            let s = settings[m.cardID]
            return Card(id: m.cardID, itemID: "manual", name: s?.nickname ?? m.name, bankName: "Manual", mask: m.mask,
                        colorHex: s?.colorHex ?? m.colorHex, countsTowardBudgets: true, needsAttention: false,
                        sortOrder: s?.sortOrder ?? m.sortOrder, isManual: true)
        })
        .sorted { ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name) }
    }

    func cardCount() throws -> Int {
        try context.fetchCount(FetchDescriptor<AccountRecord>())
            + context.fetchCount(FetchDescriptor<ManualCardRecord>())
    }

    /// Single-row lookup so detail screens don't scan every transaction in SQLite.
    func transaction(id: String) throws -> CardTransaction? {
        var editDesc = FetchDescriptor<TransactionEditRecord>(predicate: #Predicate { $0.transactionID == id })
        editDesc.fetchLimit = 1
        let edit = try context.fetch(editDesc).first

        var txDesc = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.transactionID == id })
        txDesc.fetchLimit = 1
        if let r = try context.fetch(txDesc).first, let date = LocalDate(r.date) {
            return CardTransaction(
                id: r.transactionID, accountID: r.accountID, amount: r.amount, date: date,
                authorizedDate: r.authorizedDate.flatMap(LocalDate.init), merchantName: r.merchantName,
                category: CategoryID(rawValue: edit?.categoryOverride ?? r.categoryPrimary),
                isPending: r.isPending, isExcludedFromBudgets: edit?.isExcluded ?? false, note: edit?.note,
                logoURL: r.logoURL.flatMap(URL.init(string:)),
                time: TransactionDateLine.parse(r.authorizedDatetime ?? r.datetime))
        }

        var manualDesc = FetchDescriptor<ManualTransactionRecord>(predicate: #Predicate { $0.transactionID == id })
        manualDesc.fetchLimit = 1
        if let r = try context.fetch(manualDesc).first, let date = LocalDate(r.date) {
            var t = CardTransaction(id: r.transactionID, accountID: r.accountID, amount: r.amount, date: date,
                                    merchantName: r.merchantName, category: CategoryID(rawValue: edit?.categoryOverride ?? r.categoryPrimary),
                                    isExcludedFromBudgets: edit?.isExcluded ?? false, note: edit?.note)
            t.isManual = true
            return t
        }
        return nil
    }

    func transactionLocation(id: String) throws -> String? {
        var desc = FetchDescriptor<TransactionRecord>(predicate: #Predicate { $0.transactionID == id })
        desc.fetchLimit = 1
        guard let r = try context.fetch(desc).first else { return nil }
        let parts = [r.city, r.region].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    func bankMetadata() throws -> (logos: [String: Data], colors: [String: String]) {
        var logos: [String: Data] = [:]
        var colors: [String: String] = [:]
        for item in try context.fetch(FetchDescriptor<PlaidItemRecord>()) {
            if let logo = item.logoPNG { logos[item.itemID] = logo }
            if let color = item.primaryColorHex { colors[item.itemID] = color }
        }
        return (logos, colors)
    }

    /// The card's own name, before any nickname: the bank's account name, or what the user called a
    /// manual card when adding it.
    func originalName(for cardID: String) throws -> String? {
        var accountDesc = FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.accountID == cardID })
        accountDesc.fetchLimit = 1
        if let account = try context.fetch(accountDesc).first {
            return account.name
        }
        var manualDesc = FetchDescriptor<ManualCardRecord>(predicate: #Predicate { $0.cardID == cardID })
        manualDesc.fetchLimit = 1
        return try context.fetch(manualDesc).first?.name
    }

    func budgetPlans() throws -> [BudgetPlan] {
        try context.fetch(FetchDescriptor<BudgetRecord>()).compactMap { b in
            guard let start = MonthKey(id: b.startMonth) else { return nil }
            var amounts: [MonthKey: Decimal] = [:], modes: [MonthKey: RolloverMode] = [:]
            for change in b.changes {
                guard let month = MonthKey(id: change.month) else { continue }
                if let amount = change.amount { amounts[month] = amount }
                if let mode = change.mode.flatMap(RolloverMode.init(rawValue:)) { modes[month] = mode }
            }
            return BudgetPlan(category: CategoryID(rawValue: b.category), startMonth: start, amounts: amounts, modes: modes)
        }
    }

    func recurringStreams() throws -> [RecurringStream] {
        let edits = try byKey(RecurringEditRecord.self, \.streamID)
        return try context.fetch(FetchDescriptor<RecurringStreamRecord>()).map { r in
            let edit = edits[r.streamID]
            return RecurringStream(
                id: r.streamID, accountID: r.accountID, merchantName: r.merchantName,
                category: CategoryID(rawValue: r.categoryPrimary), detailedCategory: r.categoryDetailed,
                frequency: RecurringFrequency(rawValue: r.frequency) ?? .unknown,
                direction: RecurringDirection(rawValue: r.direction) ?? .outflow,
                status: RecurringStatus(rawValue: r.status) ?? .unknown,
                lastAmount: r.lastAmount, previousAmount: r.previousAmount,
                predictedNextDate: r.predictedNextDate.flatMap(LocalDate.init),
                kindOverride: edit?.kindOverride.flatMap(RecurringKind.init(rawValue:)),
                isHidden: edit?.isHidden ?? false, isTracked: edit?.isTracked ?? false,
                logoURL: r.logoURL.flatMap(URL.init(string:)))
        }
    }

    private func byKey<M: PersistentModel>(_ type: M.Type, _ key: KeyPath<M, String>) throws -> [String: M] {
        Dictionary(try context.fetch(FetchDescriptor<M>()).map { ($0[keyPath: key], $0) }, uniquingKeysWith: { a, _ in a })
    }
}
