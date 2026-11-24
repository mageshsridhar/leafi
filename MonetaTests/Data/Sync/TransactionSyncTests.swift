import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct TransactionSyncTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let plaid = FakePlaidData()
    let secrets = KeychainStore(service: "dev.moneta.tests.\(UUID().uuidString)")
    var engine: SyncEngine { SyncEngine(context: context, plaid: plaid, secrets: secrets) }

    init() async throws {
        container = try MonetaStore.inMemory()
        container.mainContext.insert(PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Bank"))
        try container.mainContext.save()
        try await secrets.save("access-1", for: .accessToken(itemID: "item"))
    }

    private func stored() throws -> [TransactionRecord] {
        try context.fetch(FetchDescriptor<TransactionRecord>(sortBy: [SortDescriptor(\.transactionID)]))
    }
    private func item() throws -> PlaidItemRecord { try context.fetch(FetchDescriptor<PlaidItemRecord>()).first! }

    @Test func firstSyncStoresAccountsTransactionsAndCursor() async throws {
        plaid.pages[nil] = page(added: [plaidTxn("t1"), plaidTxn("t2")], next: "c1")
        let report = await engine.syncTransactions()
        #expect(report.failures.isEmpty)
        #expect(try stored().map(\.transactionID) == ["t1", "t2"])
        #expect(try context.fetch(FetchDescriptor<AccountRecord>()).first?.mask == "0000")
        #expect(try item().cursor == "c1")
    }

    @Test func followsPagesUntilDone() async throws {
        plaid.pages[nil] = page(added: [plaidTxn("t1")], next: "c1", more: true)
        plaid.pages["c1"] = page(added: [plaidTxn("t2")], next: "c2")
        _ = await engine.syncTransactions()
        #expect(plaid.cursorsSent == [nil, "c1"])
        #expect(try stored().count == 2 && item().cursor == "c2")
    }

    @Test func appliesModifiedAndRemoved() async throws {
        plaid.pages[nil] = page(added: [plaidTxn("t1", amount: 10), plaidTxn("t2")], next: "c1")
        _ = await engine.syncTransactions()
        plaid.pages["c1"] = page(modified: [plaidTxn("t1", amount: 12)], removed: ["t2"], next: "c2")
        _ = await engine.syncTransactions()
        #expect(try stored().map(\.transactionID) == ["t1"])
        #expect(try stored().first?.amount == 12)
    }

    @Test func repeatedSyncsDoNotDuplicate() async throws {
        plaid.pages[nil] = page(added: [plaidTxn("t1")], next: "c1")
        plaid.pages["c1"] = page(added: [plaidTxn("t1")], next: "c1")
        _ = await engine.syncTransactions()
        _ = await engine.syncTransactions()
        #expect(try stored().count == 1)
    }

    @Test func postedTransactionReplacesPendingAndKeepsUserEdits() async throws {
        plaid.pages[nil] = page(added: [plaidTxn("p1", pending: true)], next: "c1")
        _ = await engine.syncTransactions()
        try Ledger(context: context).setNote("Dinner", forTransaction: "p1")
        plaid.pages["c1"] = page(added: [plaidTxn("t1", pendingID: "p1")], next: "c2")
        _ = await engine.syncTransactions()
        #expect(try stored().map(\.transactionID) == ["t1"])
        #expect(try Ledger(context: context).transactions().first?.note == "Dinner")
    }

    @Test func loginRequiredFlagsTheBank() async throws {
        plaid.error = PlaidError(type: "ITEM_ERROR", code: "ITEM_LOGIN_REQUIRED", message: "login")
        let report = await engine.syncTransactions()
        #expect(try item().needsAttention)
        #expect(report.failures.isEmpty)
        plaid.error = nil
        _ = await engine.syncTransactions()
        #expect(try item().needsAttention == false)
    }

    @Test func otherErrorsAreReportedAndChangeNothing() async throws {
        plaid.error = URLError(.notConnectedToInternet)
        let report = await engine.syncTransactions()
        #expect(report.failures.map(\.itemID) == ["item"])
        #expect(try stored().isEmpty && item().cursor == nil)
    }

    @Test func refreshAsksPlaidForEveryBank() async throws {
        await engine.refreshFromBanks()
        #expect(plaid.refreshed == ["access-1"])
    }
}
