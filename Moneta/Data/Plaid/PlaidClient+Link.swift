import Foundation

struct LinkToken: Sendable, Equatable {
    let linkToken: String
    let hostedLinkURL: URL
}

struct LinkResult: Sendable, Equatable {
    let publicToken: String
    let institutionID: String?
    let institutionName: String?
}

struct LinkedItem: Sendable, Equatable {
    let accessToken: String
    let itemID: String
}

/// Linking through Hosted Link in browser mode (PL-3, see docs/spikes/hosted-link.md).
extension PlaidClient {
    static let completionRedirect = "moneta://link-complete"
    static let callbackScheme = "moneta"
    /// PL-9: as much history as Plaid allows.
    static let daysRequested = 730

    /// Creates a Hosted Link session. Pass an access token to re-login an existing bank (update mode, PL-7).
    func createLinkToken(updating accessToken: String? = nil) async throws -> LinkToken {
        var body: [String: Any] = [
            "client_name": "Moneta", "language": "en", "country_codes": ["US"],
            "user": ["client_user_id": "owner"],
            "hosted_link": ["completion_redirect_uri": Self.completionRedirect, "is_mobile_app": false],
        ]
        if let accessToken {
            body["access_token"] = accessToken
        } else {
            body["products"] = ["transactions"]
            body["transactions"] = ["days_requested": Self.daysRequested]
        }
        struct Reply: Decodable { let linkToken: String; let hostedLinkUrl: URL }
        let reply: Reply = try await post("/link/token/create", body)
        return LinkToken(linkToken: reply.linkToken, hostedLinkURL: reply.hostedLinkUrl)
    }

    /// After the sheet calls back, reads the public token(s) from the session. Empty if the user left early.
    func linkResults(for linkToken: String) async throws -> [LinkResult] {
        struct Institution: Decodable { let name: String?; let institutionId: String? }
        struct ItemAdd: Decodable { let publicToken: String; let institution: Institution? }
        struct Results: Decodable { let itemAddResults: [ItemAdd]? }
        struct Session: Decodable { let results: Results? }
        struct Reply: Decodable { let linkSessions: [Session]? }
        let reply: Reply = try await post("/link/token/get", ["link_token": linkToken])
        return (reply.linkSessions ?? []).flatMap { $0.results?.itemAddResults ?? [] }.map {
            LinkResult(publicToken: $0.publicToken, institutionID: $0.institution?.institutionId, institutionName: $0.institution?.name)
        }
    }

    func exchange(publicToken: String) async throws -> LinkedItem {
        struct Reply: Decodable { let accessToken: String; let itemId: String }
        let reply: Reply = try await post("/item/public_token/exchange", ["public_token": publicToken])
        return LinkedItem(accessToken: reply.accessToken, itemID: reply.itemId)
    }
}
