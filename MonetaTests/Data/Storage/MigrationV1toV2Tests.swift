import Foundation
import SwiftData
import Testing
@testable import Moneta

/// E-11: a store written by SchemaV1 opens with the current schema and keeps every record.
@MainActor
struct MigrationV1toV2Tests {
    @Test func v1StoreMigratesWithAllUserDataIntact() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "moneta-v1-\(UUID().uuidString).store")
        defer { MonetaStore.deleteFiles(at: url) }

        do { // Write with the released V1 schema only.
            let schema = Schema(versionedSchema: SchemaV1.self)
            let v1 = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let c = v1.mainContext
            c.insert(SchemaV1.PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Bank"))
            c.insert(SchemaV1.AccountRecord(accountID: "acc", itemID: "item", name: "Card", mask: "1", type: "credit"))
            c.insert(SchemaV1.TransactionRecord(transactionID: "t1", accountID: "acc", amount: Decimal(string: "64.21")!, date: "2026-11-23", merchantName: "TJ", categoryPrimary: "FOOD_AND_DRINK"))
            c.insert(SchemaV1.CardSettingsRecord(accountID: "acc", colorHex: "#FFFFFF", nickname: "Daily", countsTowardBudgets: false))
            c.insert(SchemaV1.TransactionEditRecord(transactionID: "t1", categoryOverride: "TRAVEL", isExcluded: true, note: "Trip"))
            let budget = SchemaV1.BudgetRecord(category: "FOOD_AND_DRINK", startMonth: "2026-06")
            c.insert(budget)
            budget.changes.append(SchemaV1.BudgetChangeRecord(month: "2026-06", amount: 500, mode: "rollOverAll"))
            c.insert(SchemaV1.RecurringEditRecord(streamID: "s1", kindOverride: "bill", isHidden: true, isTracked: false))
            try c.save()
        }

        let current = try MonetaStore.container(at: url)
        let ledger = Ledger(context: current.mainContext)
        let t = try #require(try ledger.transactions().first)
        #expect(t.amount == Decimal(string: "64.21")! && t.note == "Trip" && t.category == .travel && t.isExcludedFromBudgets)
        #expect(t.time == nil)
        let card = try #require(try ledger.cards().first)
        #expect(card.name == "Daily" && card.colorHex == "#FFFFFF" && !card.countsTowardBudgets)
        #expect(try ledger.budgetPlans().first?.amount(in: MonthKey(year: 2026, month: 6)) == 500)
        #expect(try current.mainContext.fetch(FetchDescriptor<RecurringEditRecord>()).first?.isHidden == true)
    }
}
