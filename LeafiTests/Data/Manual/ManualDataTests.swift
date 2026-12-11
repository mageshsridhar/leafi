import Foundation
import SwiftData
import Testing
@testable import Leafi

@MainActor
struct ManualDataTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }
    let today = LocalDate(year: 2026, month: 11, day: 23)

    init() throws { container = try LeafiStore.inMemory() }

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

    @Test func recurringManualExpenseCreatesActiveStreamAndMaterializesWhenDue() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#0D6B55")
        _ = try ledger.addManualTransaction(cardID: card, amount: dec("14.99"), merchant: "Gym",
                                            category: .personalCare, date: today, recurring: .monthly, today: today)
        let stream = try #require(try ledger.recurringStreams().first)
        #expect(stream.isManual && stream.isActiveOutflow)
        #expect(stream.merchantName == "Gym" && stream.lastAmount == dec("14.99") && stream.frequency == .monthly)
        #expect(stream.predictedNextDate == LocalDate(year: 2026, month: 12, day: 23))

        // Before the due date: nothing new is posted.
        #expect(try ledger.materializeDueManualRecurring(through: LocalDate(year: 2026, month: 12, day: 22)) == 0)

        // Two cycles later: posts Dec 23 and Jan 23 once each, and advances next date to Feb 23.
        let jan25 = LocalDate(year: 2027, month: 1, day: 25)
        #expect(try ledger.materializeDueManualRecurring(through: jan25) == 2)
        #expect(try ledger.materializeDueManualRecurring(through: jan25) == 0)   // idempotent
        let dates = try ledger.transactions().map(\.date).sorted()
        #expect(dates == [today, LocalDate(year: 2026, month: 12, day: 23), LocalDate(year: 2027, month: 1, day: 23)])
        #expect(try ledger.recurringStreams().first?.predictedNextDate == LocalDate(year: 2027, month: 2, day: 23))
    }

    @Test func deletingManualRecurringOrCardCleansUpStreams() throws {
        let cardA = try ledger.addManualCard(name: "A", mask: nil, colorHex: "#1D1D20")
        let cardB = try ledger.addManualCard(name: "B", mask: nil, colorHex: "#1D1D20")
        _ = try ledger.addManualTransaction(cardID: cardA, amount: 10, merchant: "S1", category: .entertainment, date: today, recurring: .weekly, today: today)
        _ = try ledger.addManualTransaction(cardID: cardB, amount: 20, merchant: "S2", category: .rentAndUtilities, date: today, recurring: .monthly, today: today)
        let streams = try ledger.recurringStreams()
        #expect(streams.count == 2)

        let s1 = try #require(streams.first { $0.accountID == cardA })
        try ledger.deleteManualRecurring(s1.id)
        #expect(try ledger.recurringStreams().map(\.merchantName) == ["S2"])

        try ledger.removeManualCard(cardB)
        #expect(try ledger.recurringStreams().isEmpty)
    }

    @Test func cancelingAndResumingManualRecurringStopsCountingAndSkipsMissedMonths() throws {
        let card = try ledger.addManualCard(name: "Cash", mask: nil, colorHex: "#0D6B55")
        _ = try ledger.addManualTransaction(cardID: card, amount: dec("20"), merchant: "Gym",
                                            category: .personalCare, date: today, recurring: .monthly, today: today)
        let stream = try #require(try ledger.recurringStreams().first)

        // Cancel it: no longer active and won't auto-post when due.
        try ledger.setStreamCanceled(true, for: stream.id, today: today)
        let canceled = try #require(try ledger.recurringStreams().first)
        #expect(canceled.isHidden && !canceled.isActiveOutflow)
        #expect(Recurring.monthlyTotal([canceled]) == 0)
        let threeMonthsLater = LocalDate(year: 2027, month: 2, day: 28)
        #expect(try ledger.materializeDueManualRecurring(through: threeMonthsLater) == 0)

        // Resume months later: advances predictedNextDate strictly past today so missed months aren't backfilled.
        try ledger.setStreamCanceled(false, for: stream.id, today: threeMonthsLater)
        let resumed = try #require(try ledger.recurringStreams().first)
        #expect(!resumed.isHidden && resumed.isActiveOutflow)
        #expect(resumed.predictedNextDate == LocalDate(year: 2027, month: 3, day: 23))
        #expect(try ledger.materializeDueManualRecurring(through: threeMonthsLater) == 0)
    }
}

/// E-11: a V2 store opens with V3 and keeps everything.
@MainActor
struct MigrationV2toV3Tests {
    @Test func v2StoreMigratesIntact() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "leafi-v2-\(UUID().uuidString).store")
        defer { LeafiStore.deleteFiles(at: url) }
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
        let current = try LeafiStore.container(at: url)
        let t = try #require(try Ledger(context: current.mainContext).transactions().first)
        #expect(t.note == "kept" && t.time != nil)
    }
}
