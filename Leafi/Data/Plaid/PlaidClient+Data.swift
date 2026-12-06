import Foundation

/// Data calls: transactions, recurring streams, refresh, institutions, item removal.
extension PlaidClient {
    /// One page of `/transactions/sync` (S-2). Pass nil for the first sync.
    func syncTransactions(accessToken: String, cursor: String?) async throws -> TransactionsSyncPage {
        struct Removed: Decodable { let transactionId: String }
        struct Reply: Decodable {
            let accounts: [PlaidAccount]; let added: [PlaidTransaction]; let modified: [PlaidTransaction]
            let removed: [Removed]; let nextCursor: String; let hasMore: Bool
        }
        var body: [String: Any] = ["access_token": accessToken, "count": 500]
        if let cursor { body["cursor"] = cursor }
        let r: Reply = try await post("/transactions/sync", body)
        return TransactionsSyncPage(accounts: r.accounts, added: r.added, modified: r.modified,
                                    removedIDs: r.removed.map(\.transactionId), nextCursor: r.nextCursor, hasMore: r.hasMore)
    }

    /// Inflow and outflow streams (S-4).
    func recurringStreams(accessToken: String) async throws -> [PlaidRecurringStream] {
        struct Reply: Decodable { let inflowStreams: [PlaidRecurringStream]; let outflowStreams: [PlaidRecurringStream] }
        let r: Reply = try await post("/transactions/recurring/get", ["access_token": accessToken])
        return r.inflowStreams.map { var s = $0; s.direction = .inflow; return s }
            + r.outflowStreams.map { var s = $0; s.direction = .outflow; return s }
    }

    /// Asks Plaid to check the bank now (S-5).
    func refreshTransactions(accessToken: String) async throws {
        struct Reply: Decodable {}
        let _: Reply = try await post("/transactions/refresh", ["access_token": accessToken])
    }

    /// Bank name, brand color and logo (V-13).
    func institution(id: String) async throws -> PlaidInstitution {
        struct Inst: Decodable { let name: String; let primaryColor: String?; let logo: String? }
        struct Reply: Decodable { let institution: Inst }
        let r: Reply = try await post("/institutions/get_by_id", [
            "institution_id": id, "country_codes": ["US"], "options": ["include_optional_metadata": true],
        ])
        return PlaidInstitution(name: r.institution.name, primaryColor: r.institution.primaryColor,
                                logoPNG: r.institution.logo.flatMap { Data(base64Encoded: $0) })
    }

    /// PL-8: the connection slot is not returned.
    /// The bank an access key belongs to (for rebuilding a lost connection).
    func institutionID(accessToken: String) async throws -> String? {
        struct Item: Decodable { let institutionId: String? }
        struct Reply: Decodable { let item: Item }
        let reply: Reply = try await post("/item/get", ["access_token": accessToken])
        return reply.item.institutionId
    }

    func removeItem(accessToken: String) async throws {
        struct Reply: Decodable {}
        let _: Reply = try await post("/item/remove", ["access_token": accessToken])
    }
}
