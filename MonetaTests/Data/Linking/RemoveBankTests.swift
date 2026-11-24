import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct RemoveBankTests {
    final class FakeRemover: PlaidRemoving, @unchecked Sendable {
        var removed: [String] = []
        func removeItem(accessToken: String) async throws { removed.append(accessToken) }
    }

    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let secrets = KeychainStore(service: "dev.moneta.tests.\(UUID().uuidString)")

    init() async throws {
        container = try MonetaStore.inMemory()
        for (item, account) in [("item-a", "acc-a"), ("item-b", "acc-b")] {
            container.mainContext.insert(PlaidItemRecord(itemID: item, institutionID: "x", institutionName: item))
            container.mainContext.insert(AccountRecord(accountID: account, itemID: item, name: account, mask: "1", type: "credit"))
            container.mainContext.insert(TransactionRecord(transactionID: "t-\(account)", accountID: account, amount: 1, date: "2026-11-01", merchantName: "M", categoryPrimary: "OTHER"))
            container.mainContext.insert(RecurringStreamRecord(streamID: "s-\(account)", accountID: account, merchantName: "S", categoryPrimary: "OTHER", frequency: "MONTHLY", direction: "outflow", status: "MATURE", lastAmount: 1))
            try await secrets.save("token-\(item)", for: .accessToken(itemID: item))
        }
        try container.mainContext.save()
    }

    @Test func removesOnlyThatBanksSyncedDataAndToken() async throws {
        let plaid = FakeRemover()
        try await BankRemoval(context: context, plaid: plaid, secrets: secrets).remove(itemID: "item-a")
        #expect(plaid.removed == ["token-item-a"])
        #expect(try context.fetch(FetchDescriptor<PlaidItemRecord>()).map(\.itemID) == ["item-b"])
        #expect(try context.fetch(FetchDescriptor<AccountRecord>()).map(\.accountID) == ["acc-b"])
        #expect(try context.fetch(FetchDescriptor<TransactionRecord>()).map(\.transactionID) == ["t-acc-b"])
        #expect(try context.fetch(FetchDescriptor<RecurringStreamRecord>()).map(\.streamID) == ["s-acc-b"])
        #expect(try await secrets.read(.accessToken(itemID: "item-a")) == nil)
        #expect(try await secrets.read(.accessToken(itemID: "item-b")) == "token-item-b")
    }

    @Test func listsOtherCardsFromTheSameBank() throws {
        context.insert(AccountRecord(accountID: "acc-a2", itemID: "item-a", name: "Savings", mask: "2", type: "depository"))
        try context.save()
        #expect(try BankRemoval.cardNames(sharingItemWith: "acc-a", in: context) == ["Savings"])
    }
}
