import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct LedgerReadTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }

    init() throws {
        container = try MonetaStore.inMemory()
        let item = PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Northline")
        item.primaryColorHex = "#1D1D20"
        context.insert(item)
        context.insert(AccountRecord(accountID: "acc", itemID: "item", name: "Rewards Card", mask: "7734", type: "credit"))
        let t = TransactionRecord(transactionID: "t1", accountID: "acc", amount: dec("64.21"), date: "2026-11-23",
                                  merchantName: "Trader Joe's", categoryPrimary: "FOOD_AND_DRINK")
        t.authorizedDate = "2026-11-22"; t.isPending = true; t.logoURL = "https://logo.example/tj.png"
        context.insert(t)
        context.insert(RecurringStreamRecord(streamID: "s1", accountID: "acc", merchantName: "Netflix", categoryPrimary: "ENTERTAINMENT",
                                             frequency: "MONTHLY", direction: "outflow", status: "MATURE", lastAmount: dec("17.49")))
        try context.save()
    }

    @Test func readsTransactionsWithPlaidValues() throws {
        let t = try #require(try ledger.transactions().first)
        #expect(t.id == "t1" && t.amount == dec("64.21") && t.category == .foodAndDrink)
        #expect(t.date == LocalDate("2026-11-23") && t.authorizedDate == LocalDate("2026-11-22"))
        #expect(t.isPending && t.logoURL?.host() == "logo.example")
    }

    @Test func userEditsOverridePlaidValues() throws {
        context.insert(TransactionEditRecord(transactionID: "t1", categoryOverride: "TRAVEL", isExcluded: true, note: "Trip"))
        try context.save()
        let t = try #require(try ledger.transactions().first)
        #expect(t.category == .travel && t.isExcludedFromBudgets && t.note == "Trip")
    }

    @Test func cardsUseBankColorUntilTheUserPicksOne() throws {
        var card = try #require(try ledger.cards().first)
        #expect(card.name == "Rewards Card" && card.bankName == "Northline" && card.mask == "7734")
        #expect(card.colorHex == "#1D1D20" && card.countsTowardBudgets)

        context.insert(CardSettingsRecord(accountID: "acc", colorHex: "#FFFFFF", nickname: "Daily", countsTowardBudgets: false))
        try context.save()
        card = try #require(try ledger.cards().first)
        #expect(card.name == "Daily" && card.colorHex == "#FFFFFF" && !card.countsTowardBudgets)
    }

    @Test func cardsWithoutABankColorGetAPreset() throws {
        context.insert(PlaidItemRecord(itemID: "item2", institutionID: "ins2", institutionName: "Plain Bank"))
        context.insert(AccountRecord(accountID: "acc2", itemID: "item2", name: "Debit", mask: "1111", type: "depository"))
        try context.save()
        let card = try #require(try ledger.cards().first { $0.id == "acc2" })
        #expect(CardColor.presets.contains(card.colorHex))
    }

    @Test func readsBudgetPlans() throws {
        let budget = BudgetRecord(category: "FOOD_AND_DRINK", startMonth: "2026-06")
        context.insert(budget)
        budget.changes.append(BudgetChangeRecord(month: "2026-06", amount: 500, mode: "rollOverAll"))
        budget.changes.append(BudgetChangeRecord(month: "2026-11", amount: nil, mode: "dontRoll"))
        try context.save()
        let plan = try #require(try ledger.budgetPlans().first)
        let jun = MonthKey(year: 2026, month: 6), nov = MonthKey(year: 2026, month: 11)
        #expect(plan.category == .foodAndDrink && plan.startMonth == jun)
        #expect(plan.amount(in: nov) == 500 && plan.mode(in: nov) == .dontRoll && plan.mode(in: jun) == .rollOverAll)
    }

    @Test func recurringStreamsCarryTheirMerchantLogo() throws {
        let record = try #require(try context.fetch(FetchDescriptor<RecurringStreamRecord>()).first)
        record.logoURL = "https://logo.example/netflix.png"
        try context.save()
        #expect(try ledger.recurringStreams().first?.logoURL?.absoluteString == "https://logo.example/netflix.png")
    }

    @Test func readsRecurringStreamsWithEdits() throws {
        context.insert(RecurringEditRecord(streamID: "s1", kindOverride: "bill", isHidden: true, isTracked: true))
        try context.save()
        let s = try #require(try ledger.recurringStreams().first)
        #expect(s.merchantName == "Netflix" && s.frequency == .monthly && s.status == .mature && s.lastAmount == dec("17.49"))
        #expect(s.kind == .bill && s.isHidden && s.isTracked)
    }

    @Test func skipsRecordsWithUnreadableDates() throws {
        context.insert(TransactionRecord(transactionID: "bad", accountID: "acc", amount: 1, date: "garbage", merchantName: "X", categoryPrimary: "OTHER"))
        try context.save()
        #expect(try ledger.transactions().map(\.id) == ["t1"])
    }
}
