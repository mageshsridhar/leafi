import Foundation
import Testing
@testable import Moneta

struct PlaidClientDataTests {
    let transport = FakeTransport()
    var client: PlaidClient {
        PlaidClient(environment: .production, credentials: PlaidCredentials(clientID: "cid", secret: "sec"), transport: transport)
    }

    @Test func decodesATransactionsSyncPage() async throws {
        transport.reply(to: "/transactions/sync", json: """
        {"accounts":[{"account_id":"acc","name":"Plaid Checking","official_name":null,"mask":"0000","type":"depository","subtype":"checking"}],
         "added":[{"transaction_id":"t1","account_id":"acc","amount":64.21,"date":"2026-11-23","authorized_date":"2026-11-22",
                   "merchant_name":"Trader Joe's","name":"TRADER JOE'S #123","pending":true,"datetime":"2026-11-23T23:42:00Z","authorized_datetime":null,"pending_transaction_id":null,
                   "logo_url":"https://plaid-merchant-logos.plaid.com/tj.png",
                   "personal_finance_category":{"primary":"FOOD_AND_DRINK","detailed":"FOOD_AND_DRINK_GROCERIES"},
                   "location":{"city":"Brooklyn","region":"NY"}},
                  {"transaction_id":"t2","account_id":"acc","amount":-12.5,"date":"2026-11-20","name":"REFUND","pending":false}],
         "modified":[],"removed":[{"transaction_id":"t0"}],"next_cursor":"c2","has_more":true}
        """)
        let page = try await client.syncTransactions(accessToken: "access", cursor: "c1")
        #expect(page.nextCursor == "c2" && page.hasMore)
        #expect(page.removedIDs == ["t0"])
        #expect(page.accounts.first?.mask == "0000")
        let t = try #require(page.added.first)
        #expect(t.amount == dec("64.21") && t.merchantName == "Trader Joe's" && t.pending)
        #expect(t.personalFinanceCategory?.detailed == "FOOD_AND_DRINK_GROCERIES" && t.location?.city == "Brooklyn")
        #expect(t.datetime == "2026-11-23T23:42:00Z" && t.authorizedDatetime == nil)
        #expect(page.added[1].displayName == "REFUND" && page.added[1].amount == dec("-12.5"))

        let body = try transport.body(of: "/transactions/sync")
        #expect(body["cursor"] as? String == "c1" && body["access_token"] as? String == "access")
        #expect(transport.requests.first?.url?.host() == "production.plaid.com")
    }

    @Test func firstSyncSendsNoCursor() async throws {
        transport.reply(to: "/transactions/sync", json: #"{"accounts":[],"added":[],"modified":[],"removed":[],"next_cursor":"c1","has_more":false}"#)
        _ = try await client.syncTransactions(accessToken: "access", cursor: nil)
        #expect(try transport.body(of: "/transactions/sync")["cursor"] == nil)
    }

    @Test func decodesRecurringStreams() async throws {
        transport.reply(to: "/transactions/recurring/get", json: """
        {"inflow_streams":[{"stream_id":"in1","account_id":"acc","description":"PAYROLL","merchant_name":null,"frequency":"BIWEEKLY",
           "last_amount":{"amount":-2940.0},"predicted_next_date":"2026-12-05","status":"MATURE","is_active":true,
           "personal_finance_category":{"primary":"INCOME","detailed":"INCOME_WAGES"},"transaction_ids":["p1","p2"]}],
         "outflow_streams":[{"stream_id":"out1","account_id":"acc","description":"NETFLIX","merchant_name":"Netflix","frequency":"MONTHLY",
           "last_amount":{"amount":17.49},"predicted_next_date":"2026-11-29","status":"MATURE","is_active":true,
           "personal_finance_category":{"primary":"ENTERTAINMENT","detailed":"ENTERTAINMENT_TV_AND_MOVIES"},"transaction_ids":["n1","n2"]}]}
        """)
        let streams = try await client.recurringStreams(accessToken: "access")
        #expect(streams.count == 2)
        let netflix = try #require(streams.first { $0.streamId == "out1" })
        #expect(netflix.direction == .outflow && netflix.lastAmount.amount == dec("17.49") && netflix.displayName == "Netflix")
        #expect(netflix.transactionIds == ["n1", "n2"])
        #expect(streams.first { $0.streamId == "in1" }?.direction == .inflow)
    }

    @Test func refreshesTransactions() async throws {
        transport.reply(to: "/transactions/refresh", json: #"{"request_id":"r"}"#)
        try await client.refreshTransactions(accessToken: "access")
        #expect(try transport.body(of: "/transactions/refresh")["access_token"] as? String == "access")
    }

    @Test func readsInstitutionColorAndLogo() async throws {
        transport.reply(to: "/institutions/get_by_id", json: ##"{"institution":{"institution_id":"ins_1","name":"First Bank","primary_color":"#1f3fa8","logo":"aGVsbG8="}}"##)
        let institution = try await client.institution(id: "ins_1")
        #expect(institution.name == "First Bank" && institution.primaryColor == "#1f3fa8" && institution.logoPNG == Data("hello".utf8))
        let options = try transport.body(of: "/institutions/get_by_id")["options"] as? [String: Any]
        #expect(options?["include_optional_metadata"] as? Bool == true)
    }

    @Test func removesAnItem() async throws {
        transport.reply(to: "/item/remove", json: #"{"request_id":"r"}"#)
        try await client.removeItem(accessToken: "access")
        #expect(transport.requests.count == 1)
    }
}
