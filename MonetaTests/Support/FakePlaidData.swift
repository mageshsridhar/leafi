import Foundation
@testable import Moneta

/// Scripted Plaid data for sync tests.
final class FakePlaidData: PlaidDataSource, @unchecked Sendable {
    var pages: [String?: TransactionsSyncPage] = [:]   // keyed by cursor sent
    var streams: [PlaidRecurringStream] = []
    var error: Error?
    private(set) var refreshed: [String] = []
    private(set) var cursorsSent: [String?] = []

    func syncTransactions(accessToken: String, cursor: String?) async throws -> TransactionsSyncPage {
        if let error { throw error }
        cursorsSent.append(cursor)
        return pages[cursor] ?? TransactionsSyncPage(accounts: [], added: [], modified: [], removedIDs: [], nextCursor: cursor ?? "c0", hasMore: false)
    }
    func recurringStreams(accessToken: String) async throws -> [PlaidRecurringStream] {
        if let error { throw error }
        return streams
    }
    func refreshTransactions(accessToken: String) async throws { refreshed.append(accessToken) }
}

func plaidTxn(_ id: String, amount: Decimal = 10, date: String = "2026-11-10", pending: Bool = false,
              pendingID: String? = nil, merchant: String = "Shop", category: String = "FOOD_AND_DRINK") -> PlaidTransaction {
    PlaidTransaction(transactionId: id, accountId: "acc", amount: amount, date: date, authorizedDate: nil, merchantName: merchant,
                     name: merchant.uppercased(), pending: pending, pendingTransactionId: pendingID, logoUrl: nil,
                     personalFinanceCategory: PlaidCategory(primary: category, detailed: nil), location: nil)
}

let plaidAccount = PlaidAccount(accountId: "acc", name: "Plaid Checking", officialName: nil, mask: "0000", type: "depository", subtype: "checking")

func page(added: [PlaidTransaction] = [], modified: [PlaidTransaction] = [], removed: [String] = [], next: String, more: Bool = false) -> TransactionsSyncPage {
    TransactionsSyncPage(accounts: [plaidAccount], added: added, modified: modified, removedIDs: removed, nextCursor: next, hasMore: more)
}
