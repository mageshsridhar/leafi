import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct ManualDataTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }
    let today = LocalDate(year: 2026, month: 11, day: 23)

    init() throws { container = try MonetaStore.inMemory() }

    @Test func manualCardsAppearAlongsideLinkedOnes() throws {
        context.insert(PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Bank"))
        context.insert(AccountRecord(accountID: "acc", itemID: "item", name: "Linked", mask: "1", type: "credit"))
        try context.save()
        let id = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#0D6B55")
        let cards = try ledger.cards()
        #expect(cards.count == 2)
        let manual = try #require(cards.first { $0.id == id })
        #expect(manual.isManual && manual.name == "Cash" && manual.colorHex == "#0D6B55" && manual.bankName == "Manual")
        #expect(cards.first { $0.id == "acc" }?.isManual == false)
    }

    @Test func manualExpensesAreRegularTransactions() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: "0000", colorHex: "#1D1D20")
        let id = try ledger.addManualTransaction(cardID: card, amount: dec("12.50"), merchant: "Farmers Market", category: .foodAndDrink, date: today)
        let t = try #require(try ledger.transactions().first { $0.id == id })
        #expect(t.isManual && t.amount == dec("12.50") && t.merchantName == "Farmers Market" && t.category == .foodAndDrink && t.date == today)
        // Counts like any other spending.
        #expect(Spending.walletTotal(try ledger.transactions(), in: today.monthKey) == dec("12.50"))
    }

    @Test func expensesCanBeAddedToLinkedCardsToo() throws {
        context.insert(AccountRecord(accountID: "acc", itemID: "item", name: "Linked", mask: "1", type: "credit"))
        try context.save()
        let id = try ledger.addManualTransaction(cardID: "acc", amount: 5, merchant: "Parking", category: .transportation, date: today)
        #expect(try ledger.transactions().first { $0.id == id }?.accountID == "acc")
    }

    @Test func editsWorkOnManualExpenses() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#1D1D20")
        let id = try ledger.addManualTransaction(cardID: card, amount: 9, merchant: "Snack", category: .foodAndDrink, date: today)
        try ledger.setNote("Vending machine", forTransaction: id)
        #expect(try ledger.transactions().first { $0.id == id }?.note == "Vending machine")
    }

    @Test func deletingAManualExpense() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#1D1D20")
        let id = try ledger.addManualTransaction(cardID: card, amount: 9, merchant: "Snack", category: .foodAndDrink, date: today)
        try ledger.setNote("x", forTransaction: id)
        try ledger.deleteManualTransaction(id)
        #expect(try ledger.transactions().isEmpty)
        #expect(try context.fetch(FetchDescriptor<TransactionEditRecord>()).isEmpty)
    }

    @Test func removingAManualCardRemovesItsExpenses() throws {
        let keep = try ledger.addManualCard(name: "Keep", mask: nil, colorHex: "#1D1D20")
        let drop = try ledger.addManualCard(name: "Drop", mask: nil, colorHex: "#1D1D20")
        _ = try ledger.addManualTransaction(cardID: keep, amount: 1, merchant: "A", category: .other, date: today)
        _ = try ledger.addManualTransaction(cardID: drop, amount: 2, merchant: "B", category: .other, date: today)
        try ledger.removeManualCard(drop)
        #expect(try ledger.cards().map(\.id) == [keep])
        #expect(try ledger.transactions().map(\.merchantName) == ["A"])
    }

    @Test func manualDataRejectsBadInput() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#1D1D20")
        #expect(throws: LedgerError.invalidManualEntry) { try ledger.addManualTransaction(cardID: card, amount: 0, merchant: "A", category: .other, date: today) }
        #expect(throws: LedgerError.invalidManualEntry) { try ledger.addManualTransaction(cardID: card, amount: 3, merchant: "  ", category: .other, date: today) }
        #expect(throws: LedgerError.invalidManualEntry) { try ledger.addManualCard(name: " ", mask: nil, colorHex: "#1D1D20") }
    }
}

/// E-11: a V2 store opens with V3 and keeps everything.
@MainActor
struct MigrationV2toV3Tests {
    @Test func v2StoreMigratesIntact() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "moneta-v2-\(UUID().uuidString).store")
        defer { MonetaStore.deleteFiles(at: url) }
        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let v2 = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let c = v2.mainContext
            let t = SchemaV2.TransactionRecord(transactionID: "t1", accountID: "acc", amount: 10, date: "2026-11-23", merchantName: "TJ", categoryPrimary: "FOOD_AND_DRINK")
            t.datetime = "2026-11-23T18:00:00Z"
            c.insert(t)
            c.insert(SchemaV2.TransactionEditRecord(transactionID: "t1", note: "kept"))
            try c.save()
        }
        let current = try MonetaStore.container(at: url)
        let t = try #require(try Ledger(context: current.mainContext).transactions().first)
        #expect(t.note == "kept" && t.time != nil)
    }
}
