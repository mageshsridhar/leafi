import Foundation
import SwiftData

/// The Plaid calls recovery needs: which bank an access key belongs to, and that bank's details.
protocol InstitutionLookup: Sendable {
    func institutionID(accessToken: String) async throws -> String?
    func institution(id: String) async throws -> PlaidInstitution
}

extension PlaidClient: InstitutionLookup {}

/// Rebuilds banks whose records were lost but whose access keys are still in the Keychain (for
/// example, linked while the app was running on temporary storage). A key is only used for the mode
/// it was made in (Plaid's keys start with "access-sandbox-" or "access-production-"), and a
/// removed bank's key is deleted, so this never brings back a bank on purpose taken away. It uses
/// no new Plaid connection: the bank is still linked; only the app had forgotten it.
@MainActor
struct ConnectionRecovery {
    let context: ModelContext
    let secrets: SecretStore
    let lookup: InstitutionLookup

    /// Returns how many banks were rebuilt.
    func recover(in environment: PlaidEnvironment) async -> Int {
        guard let ids = try? await secrets.accessTokenItemIDs(), !ids.isEmpty else { return 0 }
        let known = Set(((try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? []).map(\.itemID))
        var restored = 0
        for itemID in ids where !known.contains(itemID) {
            guard let token = try? await secrets.read(.accessToken(itemID: itemID)),
                  token.hasPrefix("access-\(environment.rawValue)-") else { continue }
            let institutionID = (try? await lookup.institutionID(accessToken: token)) ?? nil
            var institution: PlaidInstitution?
            if let institutionID { institution = try? await lookup.institution(id: institutionID) }
            let item = PlaidItemRecord(itemID: itemID, institutionID: institutionID ?? "", institutionName: institution?.name ?? "Bank")
            item.primaryColorHex = institution?.primaryColor
            item.logoPNG = institution?.logoPNG
            context.insert(item)
            restored += 1
        }
        if restored > 0 { try? context.save() }
        return restored
    }
}
