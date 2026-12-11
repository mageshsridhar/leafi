import Foundation
import SwiftData

protocol PlaidRemoving: Sendable {
    func removeItem(accessToken: String) async throws
}

extension PlaidClient: PlaidRemoving {}

/// PL-8: removes a bank login and the synced data that came from it. The connection slot
/// is not returned by Plaid. User edits stay (E-12); they're keyed by Plaid IDs and simply
/// go unused.
@MainActor
struct BankRemoval {
    let context: ModelContext
    let plaid: PlaidRemoving
    let secrets: SecretStore

    func remove(itemID: String) async throws {
        if let token = try await secrets.read(.accessToken(itemID: itemID)) {
            try await plaid.removeItem(accessToken: token)
            try await secrets.delete(.accessToken(itemID: itemID))
        }
        let accounts = Set(try context.fetch(FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.itemID == itemID })).map(\.accountID))
        try context.delete(model: TransactionRecord.self, where: #Predicate { accounts.contains($0.accountID) })
        try context.delete(model: RecurringStreamRecord.self, where: #Predicate { accounts.contains($0.accountID) })
        try context.delete(model: AccountRecord.self, where: #Predicate { $0.itemID == itemID })
        try context.delete(model: PlaidItemRecord.self, where: #Predicate { $0.itemID == itemID })
        try context.save()
    }

    /// Other cards that come from the same bank login and would be removed too.
    static func cardNames(sharingItemWith accountID: String, in context: ModelContext) throws -> [String] {
        var desc = FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.accountID == accountID })
        desc.fetchLimit = 1
        guard let itemID = try context.fetch(desc).first?.itemID else { return [] }
        return try context.fetch(FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.itemID == itemID && $0.accountID != accountID })).map(\.name)
    }
}
