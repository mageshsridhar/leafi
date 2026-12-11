import Foundation
import SwiftData
import Testing
@testable import Leafi

struct CSVImportTests {
    @Test func parsesStandardCSVWithRefundsQuotesAndCategories() throws {
        let csv = """
        Date,Merchant,Category,Amount
        2026-08-30,Amazon,GENERAL_MERCHANDISE,39.38
        08/25/2026,"Trader Joe's, Inc.",Grocery,$51.77
        "Aug 20, 2026",Amazon,Merchandise,-18.50
        2026-08-15,Shell,Gas/Automotive,44.00
        """
        let rows = try TransactionCSVImport.parse(csv)
        #expect(rows.count == 4)
        #expect(rows[0].date == LocalDate(year: 2026, month: 8, day: 30))
        #expect(rows[0].merchant == "Amazon" && rows[0].category == .generalMerchandise && rows[0].amount == dec("39.38"))
        #expect(rows[1].merchant == "Trader Joe's, Inc." && rows[1].category == .foodAndDrink && rows[1].amount == dec("51.77"))
        #expect(rows[2].amount == dec("-18.50") && rows[2].category == .generalMerchandise)
        #expect(rows[3].category == .transportation && rows[3].amount == dec("44.00"))
    }

    @Test func parsesSplitDebitCreditColumnsAndInvertSigns() throws {
        let csv = """
        Transaction Date,Description,Category,Debit,Credit
        2026-07-04,Chipotle,Dining,14.25,
        2026-07-05,Amazon Refund,Merchandise,,19.99
        """
        let rows = try TransactionCSVImport.parse(csv)
        #expect(rows.map(\.amount) == [dec("-19.99"), dec("14.25")])

        let flipped = try TransactionCSVImport.parse("Date,Description,Amount\r\n2026-07-04,Coffee,-5.50\r\n2026-07-05,Tea,-3.25\r\n", invertSigns: true)
        #expect(flipped.count == 2)
        #expect(flipped.map(\.amount) == [dec("3.25"), dec("5.50")])
    }

    @Test func deduplicatesByMultisetCount() throws {
        let day = LocalDate(year: 2026, month: 8, day: 30)
        let existing = [
            CardTransaction(id: "p1", accountID: "c1", amount: dec("10.00"), date: day, merchantName: "Amazon", category: .generalMerchandise)
        ]
        let candidates = [
            ImportedTransaction(id: 0, date: day, merchant: "Amazon", category: .generalMerchandise, amount: dec("10.00")),
            ImportedTransaction(id: 1, date: day, merchant: "Amazon", category: .generalMerchandise, amount: dec("10.00")),
            ImportedTransaction(id: 2, date: day, merchant: "Target", category: .generalMerchandise, amount: dec("25.00"))
        ]
        let result = TransactionCSVImport.deduplicate(candidates, existing: existing)
        #expect(result.duplicateCount == 1)
        #expect(result.unique.count == 2)
        #expect(result.unique.map(\.amount) == [dec("10.00"), dec("25.00")])
    }

    @MainActor
    @Test func bulkImportAttachesToLinkedCardIncludingRefunds() throws {
        let container = try LeafiStore.inMemory()
        let context = container.mainContext
        context.insert(PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Example Bank"))
        context.insert(AccountRecord(accountID: "acc-1234", itemID: "item", name: "Card", mask: "1234", type: "credit"))
        try context.save()

        let entries = [
            ImportedTransaction(id: 0, date: LocalDate(year: 2026, month: 8, day: 10), merchant: "Amazon", category: .generalMerchandise, amount: dec("50.00")),
            ImportedTransaction(id: 1, date: LocalDate(year: 2026, month: 8, day: 12), merchant: "Amazon", category: .generalMerchandise, amount: dec("-12.50"))
        ]
        let ledger = Ledger(context: context)
        let count = try ledger.importManualTransactions(entries, cardID: "acc-1234")
        #expect(count == 2)
        let txns = try ledger.transactions()
        #expect(txns.count == 2)
        #expect(Spending.walletTotal(txns, in: MonthKey(year: 2026, month: 8)) == dec("37.50"))
    }
}
