import Foundation
import SwiftData

/// The Plaid calls linking needs (E-9).
protocol PlaidLinking: Sendable {
    func createLinkToken(updating accessToken: String?) async throws -> LinkToken
    func linkResults(for linkToken: String) async throws -> [LinkResult]
    func exchange(publicToken: String) async throws -> LinkedItem
    func institution(id: String) async throws -> PlaidInstitution
}

extension PlaidClient: PlaidLinking {}

/// Shows a web page in a secure sheet and returns the callback URL. Throws
/// `CancellationError` when the user closes the sheet.
protocol WebAuthenticating: Sendable {
    @MainActor func authenticate(url: URL, callbackScheme: String) async throws -> URL
}

enum LinkError: Error, Equatable {
    case connectionLimitReached
    case missingAccessToken
    /// The store isn't open (phone locked): a link now would be lost and still use a connection.
    case storeUnavailable
}

enum LinkOutcome: Equatable {
    case linked(itemIDs: [String])
    case cancelled
}

/// Adds and re-logs-in banks through Hosted Link (PL-3 to PL-7, AA-1 to AA-3).
@MainActor
final class LinkService {
    private let context: ModelContext
    private let plaid: PlaidLinking
    private let secrets: SecretStore
    private let settings: AppSettings
    private let web: WebAuthenticating

    init(context: ModelContext, plaid: PlaidLinking, secrets: SecretStore, settings: AppSettings, web: WebAuthenticating) {
        self.context = context
        self.plaid = plaid
        self.secrets = secrets
        self.settings = settings
        self.web = web
    }

    func addAccount() async throws -> LinkOutcome {
        let env = settings.environment
        guard settings.canAddConnection(in: env) else { throw LinkError.connectionLimitReached }
        let token = try await plaid.createLinkToken(updating: nil)
        guard try await runSheet(token) else { return .cancelled }
        let results = try await plaid.linkResults(for: token.linkToken)
        guard !results.isEmpty else { return .cancelled }

        var itemIDs: [String] = []
        for result in results {
            let linked = try await plaid.exchange(publicToken: result.publicToken)
            try await secrets.save(linked.accessToken, for: .accessToken(itemID: linked.itemID))
            var institution: PlaidInstitution?
            if let id = result.institutionID { institution = try? await plaid.institution(id: id) }
            let item = PlaidItemRecord(itemID: linked.itemID, institutionID: result.institutionID ?? "",
                                       institutionName: institution?.name ?? result.institutionName ?? "Bank")
            item.primaryColorHex = institution?.primaryColor
            item.logoPNG = institution?.logoPNG
            context.insert(item)
            settings.recordNewConnection(in: env)
            itemIDs.append(linked.itemID)
        }
        try context.save()
        return .linked(itemIDs: itemIDs)
    }

    /// PL-7: update mode reuses the connection, so it isn't counted.
    func reconnect(itemID: String) async throws {
        guard let accessToken = try await secrets.read(.accessToken(itemID: itemID)) else { throw LinkError.missingAccessToken }
        let token = try await plaid.createLinkToken(updating: accessToken)
        guard try await runSheet(token) else { return }
        var desc = FetchDescriptor<PlaidItemRecord>(predicate: #Predicate { $0.itemID == itemID })
        desc.fetchLimit = 1
        let item = try context.fetch(desc).first
        item?.needsAttention = false
        try context.save()
    }

    /// True when Plaid called back; false when the user closed the sheet.
    private func runSheet(_ token: LinkToken) async throws -> Bool {
        do {
            _ = try await web.authenticate(url: token.hostedLinkURL, callbackScheme: PlaidClient.callbackScheme)
            return true
        } catch is CancellationError {
            return false
        }
    }
}
