import Foundation
import Testing
@testable import Moneta

struct PlaidClientLinkTests {
    let transport = FakeTransport()
    var client: PlaidClient {
        PlaidClient(environment: .sandbox, credentials: PlaidCredentials(clientID: "cid", secret: "sec"), transport: transport)
    }

    @Test func createsHostedLinkTokenWithCustomSchemeReturn() async throws {
        transport.reply(to: "/link/token/create", json: #"{"link_token":"link-sandbox-1","hosted_link_url":"https://secure.plaid.com/hl/abc","expiration":"2026-11-24T04:09:47Z","request_id":"r"}"#)
        let token = try await client.createLinkToken()
        #expect(token.linkToken == "link-sandbox-1")
        #expect(token.hostedLinkURL.absoluteString == "https://secure.plaid.com/hl/abc")

        let body = try transport.body(of: "/link/token/create")
        #expect(body["client_id"] as? String == "cid" && body["secret"] as? String == "sec")
        #expect(body["products"] as? [String] == ["transactions"])
        let hosted = body["hosted_link"] as? [String: Any]
        #expect(hosted?["completion_redirect_uri"] as? String == "moneta://link-complete")
        #expect(hosted?["is_mobile_app"] as? Bool == false)
        #expect(body["redirect_uri"] == nil)
        #expect((body["transactions"] as? [String: Any])?["days_requested"] as? Int == 730)
        #expect(transport.requests.first?.url?.host() == "sandbox.plaid.com")
    }

    @Test func updateModeSendsTheAccessTokenAndNoProducts() async throws {
        transport.reply(to: "/link/token/create", json: #"{"link_token":"l","hosted_link_url":"https://secure.plaid.com/hl/x","expiration":"2026-11-24T04:09:47Z"}"#)
        _ = try await client.createLinkToken(updating: "access-1")
        let body = try transport.body(of: "/link/token/create")
        #expect(body["access_token"] as? String == "access-1")
        #expect(body["products"] == nil)
    }

    @Test func readsPublicTokensFromTheLinkSession() async throws {
        transport.reply(to: "/link/token/get", json: #"{"link_sessions":[{"results":{"item_add_results":[{"public_token":"public-1","institution":{"name":"Platypus OAuth Bank","institution_id":"ins_127287"}}]}}]}"#)
        let results = try await client.linkResults(for: "link-1")
        #expect(results == [LinkResult(publicToken: "public-1", institutionID: "ins_127287", institutionName: "Platypus OAuth Bank")])
    }

    @Test func noResultsWhenTheUserLeftEarly() async throws {
        transport.reply(to: "/link/token/get", json: #"{"link_sessions":[{"results":null}]}"#)
        #expect(try await client.linkResults(for: "link-1").isEmpty)
    }

    @Test func exchangesThePublicToken() async throws {
        transport.reply(to: "/item/public_token/exchange", json: #"{"access_token":"access-sandbox-9","item_id":"item-9"}"#)
        let item = try await client.exchange(publicToken: "public-1")
        #expect(item == LinkedItem(accessToken: "access-sandbox-9", itemID: "item-9"))
    }

    @Test func surfacesPlaidErrors() async throws {
        transport.reply(to: "/item/public_token/exchange", status: 400, json: #"{"error_type":"INVALID_INPUT","error_code":"INVALID_PUBLIC_TOKEN","error_message":"bad token","display_message":null}"#)
        await #expect(throws: PlaidError(type: "INVALID_INPUT", code: "INVALID_PUBLIC_TOKEN", message: "bad token")) {
            try await client.exchange(publicToken: "x")
        }
    }

    @Test func decodesAmountsExactly() throws {
        struct Box: Decodable { let amount: Decimal }
        let box = try PlaidClient.decoder.decode(Box.self, from: Data(#"{"amount": 64.21}"#.utf8))
        #expect(box.amount == dec("64.21"))
    }
}
