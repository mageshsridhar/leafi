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
        let missing = ids.filter { !known.contains($0) }
        guard !missing.isEmpty else { return 0 }

        let prefix = "access-\(environment.rawValue)-"
        let secrets = self.secrets
        let lookup = self.lookup

        let recovered: [(itemID: String, institutionID: String, institution: PlaidInstitution?)] = await withTaskGroup(
            of: (String, String, PlaidInstitution?)?.self
        ) { group in
            for itemID in missing {
                group.addTask {
                    guard let token = try? await secrets.read(.accessToken(itemID: itemID)),
                          token.hasPrefix(prefix) else { return nil }
                    let institutionID = (try? await lookup.institutionID(accessToken: token)) ?? nil
                    var institution: PlaidInstitution?
                    if let institutionID { institution = try? await lookup.institution(id: institutionID) }
                    return (itemID, institutionID ?? "", institution)
                }
            }
            var result: [(String, String, PlaidInstitution?)] = []
            for await item in group { if let item { result.append(item) } }
            return result
        }

        for entry in recovered {
            let item = PlaidItemRecord(itemID: entry.itemID, institutionID: entry.institutionID,
                                       institutionName: entry.institution?.name ?? "Bank")
            item.primaryColorHex = entry.institution?.primaryColor
            item.logoPNG = entry.institution?.logoPNG
            context.insert(item)
        }
        if !recovered.isEmpty { try? context.save() }
        return recovered.count
    }
}
