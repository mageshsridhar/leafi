import Foundation
import SwiftData
import Testing
@testable import Leafi

@MainActor
struct LedgerWriteTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }
    let nov = MonthKey(year: 2026, month: 11)

    init() throws {
        container = try LeafiStore.inMemory()
        context.insert(PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Bank"))
        context.insert(AccountRecord(accountID: "acc", itemID: "item", name: "Card", mask: "1", type: "credit"))
        context.insert(TransactionRecord(transactionID: "t1", accountID: "acc", amount: 10, date: "2026-11-10", merchantName: "M", categoryPrimary: "FOOD_AND_DRINK"))
        context.insert(RecurringStreamRecord(streamID: "s1", accountID: "acc", merchantName: "N", categoryPrimary: "ENTERTAINMENT", frequency: "MONTHLY", direction: "outflow", status: "EARLY_DETECTION", lastAmount: 8))
        try context.save()
    }

    private func txn() throws -> CardTransaction { try #require(try ledger.transactions().first) }

    @Test func changesAndClearsATransactionCategory() throws {
        try ledger.setCategory(.travel, forTransaction: "t1")
        #expect(try txn().category == .travel)
        try ledger.setCategory(nil, forTransaction: "t1")
        #expect(try txn().category == .foodAndDrink)
    }

    @Test func excludesAndNotesATransaction() throws {
        try ledger.setExcluded(true, forTransaction: "t1")
        try ledger.setNote("  Dinner with Sam  ", forTransaction: "t1")
        #expect(try txn().isExcludedFromBudgets)
        #expect(try txn().note == "Dinner with Sam")
        try ledger.setNote("   ", forTransaction: "t1")
        #expect(try txn().note == nil)
    }

    @Test func notesAreCappedAt280Characters() throws {
        try ledger.setNote(String(repeating: "a", count: 300), forTransaction: "t1")
        #expect(try txn().note?.count == 280)
    }

    @Test func editsNeverTouchSyncedRecords() throws {
        try ledger.setCategory(.travel, forTransaction: "t1")
        #expect(try context.fetch(FetchDescriptor<TransactionRecord>()).first?.categoryPrimary == "FOOD_AND_DRINK")
    }

    @Test func updatesCardSettings() throws {
        try ledger.setCardColor("#FFFFFF", for: "acc")
        try ledger.setNickname("Daily", for: "acc")
        try ledger.setCountsTowardBudgets(false, for: "acc")
        let card = try #require(try ledger.cards().first)
        #expect(card.colorHex == "#FFFFFF" && card.name == "Daily" && !card.countsTowardBudgets)
        try ledger.setNickname("", for: "acc")
        #expect(try ledger.cards().first?.name == "Card")
    }

    /// The name the bank (or the user, for a manual card) gave it, shown when renaming and used
    /// again if the new name is cleared.
    @Test func keepsTheOriginalNameUnderANickname() throws {
        try ledger.setNickname("Daily", for: "acc")
        #expect(try ledger.originalName(for: "acc") == "Card")
        let manual = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#000000")
        try ledger.setNickname("Wallet cash", for: manual)
        #expect(try ledger.originalName(for: manual) == "Cash")
        #expect(try ledger.originalName(for: "missing") == nil)
    }

    @Test func savesANewCardOrder() throws {
        context.insert(AccountRecord(accountID: "acc2", itemID: "item", name: "Other", mask: "2", type: "credit"))
        let manual = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#000000")
        #expect(try ledger.cards().map(\.id) == ["acc", manual, "acc2"])   // same order, so by name
        try ledger.setCardOrder(["acc2", "acc", manual])
        #expect(try ledger.cards().map(\.id) == ["acc2", "acc", manual])
        try ledger.setCardOrder([manual, "acc2", "acc"])
        #expect(try ledger.cards().map(\.id) == [manual, "acc2", "acc"])
    }

    @Test func createsAndUpdatesABudgetFromAMonth() throws {
        try ledger.createBudget(.foodAndDrink, amount: 500, mode: .rollOverAll, startingIn: MonthKey(year: 2026, month: 6))
        try ledger.updateBudget(.foodAndDrink, amount: 300, from: nov)
        try ledger.updateBudget(.foodAndDrink, mode: .dontRoll, from: nov)
        let plan = try #require(try ledger.budgetPlans().first)
        #expect(plan.amount(in: MonthKey(year: 2026, month: 10)) == 500 && plan.amount(in: nov) == 300)
        #expect(plan.mode(in: nov) == .dontRoll && plan.mode(in: MonthKey(year: 2026, month: 10)) == .rollOverAll)
        #expect(try context.fetch(FetchDescriptor<BudgetChangeRecord>()).count == 2)
    }

    @Test func cannotCreateTwoBudgetsForOneCategory() throws {
        try ledger.createBudget(.foodAndDrink, amount: 500, mode: .rollOverAll, startingIn: nov)
        #expect(throws: LedgerError.budgetExists) {
            try ledger.createBudget(.foodAndDrink, amount: 100, mode: .dontRoll, startingIn: nov)
        }
    }

    @Test func deletesABudget() throws {
        try ledger.createBudget(.foodAndDrink, amount: 500, mode: .rollOverAll, startingIn: nov)
        try ledger.deleteBudget(.foodAndDrink)
        #expect(try ledger.budgetPlans().isEmpty)
    }

    @Test func editsRecurringStreams() throws {
        try ledger.setStreamKind(.bill, for: "s1")
        try ledger.setStreamTracked(true, for: "s1")
        try ledger.setStreamHidden(true, for: "s1")
        let s = try #require(try ledger.recurringStreams().first)
        #expect(s.kind == .bill && s.isTracked && s.isHidden)
    }
}
