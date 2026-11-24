import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct SyncedModelsTests {
    @Test func storesAndReadsSyncedRecords() throws {
        let container = try MonetaStore.inMemory()
        let context = container.mainContext
        context.insert(PlaidItemRecord(itemID: "item-1", institutionID: "ins_1", institutionName: "First Bank"))
        context.insert(AccountRecord(accountID: "acc-1", itemID: "item-1", name: "Everyday Debit", mask: "4821", type: "depository"))
        context.insert(TransactionRecord(transactionID: "t-1", accountID: "acc-1", amount: Decimal(string: "64.21")!,
                                         date: "2026-11-23", merchantName: "Trader Joe's", categoryPrimary: "FOOD_AND_DRINK"))
        context.insert(RecurringStreamRecord(streamID: "s-1", accountID: "acc-1", merchantName: "Spotify",
                                             categoryPrimary: "ENTERTAINMENT", frequency: "MONTHLY", direction: "outflow",
                                             status: "MATURE", lastAmount: Decimal(string: "11.99")!))
        try context.save()

        #expect(try context.fetch(FetchDescriptor<PlaidItemRecord>()).first?.institutionName == "First Bank")
        #expect(try context.fetch(FetchDescriptor<AccountRecord>()).first?.mask == "4821")
        #expect(try context.fetch(FetchDescriptor<TransactionRecord>()).first?.amount == Decimal(string: "64.21")!)
        #expect(try context.fetch(FetchDescriptor<RecurringStreamRecord>()).first?.lastAmount == Decimal(string: "11.99")!)
    }

    @Test func plaidIDsAreUnique() throws {
        let container = try MonetaStore.inMemory()
        let context = container.mainContext
        context.insert(TransactionRecord(transactionID: "t-1", accountID: "a", amount: 1, date: "2026-11-01", merchantName: "Old", categoryPrimary: "OTHER"))
        try context.save()
        context.insert(TransactionRecord(transactionID: "t-1", accountID: "a", amount: 2, date: "2026-11-01", merchantName: "New", categoryPrimary: "OTHER"))
        try context.save()
        let all = try context.fetch(FetchDescriptor<TransactionRecord>())
        #expect(all.count == 1)
        #expect(all.first?.merchantName == "New")
    }

    @Test func persistsAcrossReopen() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "moneta-\(UUID().uuidString).store")
        defer { MonetaStore.deleteFiles(at: url) }
        do {
            let container = try MonetaStore.container(at: url)
            let context = container.mainContext
            context.insert(PlaidItemRecord(itemID: "item-1", institutionID: "ins_1", institutionName: "First Bank"))
            try context.save()
        }
        let container = try MonetaStore.container(at: url)
        #expect(try container.mainContext.fetch(FetchDescriptor<PlaidItemRecord>()).count == 1)
    }
}
