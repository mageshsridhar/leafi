import Foundation
import SwiftData
import Testing
@testable import Leafi

/// A bank's access key lives in the Keychain, which survives even if its record in the store was
/// lost (say, linked while the app was running on temporary storage). Recovery rebuilds the record
/// from the key, so the bank comes back without using another of Plaid's Trial connections.
@MainActor
struct ConnectionRecoveryTests {
    let container: ModelContainer
    let secrets = KeychainStore(service: "dev.leafi.tests.\(UUID().uuidString)")

    init() throws { container = try LeafiStore.inMemory() }

    final class FakeLookup: InstitutionLookup, @unchecked Sendable {
        var institutionIDs: [String: String] = [:]        // access token → institution ID
        private(set) var looked: [String] = []
        func institutionID(accessToken: String) async throws -> String? { looked.append(accessToken); return institutionIDs[accessToken] }
        func institution(id: String) async throws -> PlaidInstitution {
            PlaidInstitution(name: id == "ins_1" ? "First Bank" : "Other Bank", primaryColor: "#123456", logoPNG: nil)
        }
    }

    private func items() throws -> [PlaidItemRecord] { try container.mainContext.fetch(FetchDescriptor<PlaidItemRecord>()) }

    @Test func rebuildsABankWhoseRecordWasLost() async throws {
        try await secrets.save("access-production-aaa", for: .accessToken(itemID: "item-a"))
        let lookup = FakeLookup(); lookup.institutionIDs["access-production-aaa"] = "ins_1"
        let restored = await ConnectionRecovery(context: container.mainContext, secrets: secrets, lookup: lookup).recover(in: .production)
        #expect(restored == 1)
        let item = try #require(try items().first)
        #expect(item.itemID == "item-a" && item.institutionID == "ins_1" && item.institutionName == "First Bank")
        #expect(item.primaryColorHex == "#123456")
    }

    @Test func leavesBanksThatAreStillThereAlone() async throws {
        try await secrets.save("access-production-aaa", for: .accessToken(itemID: "item-a"))
        container.mainContext.insert(PlaidItemRecord(itemID: "item-a", institutionID: "ins_1", institutionName: "First Bank"))
        let lookup = FakeLookup()
        let restored = await ConnectionRecovery(context: container.mainContext, secrets: secrets, lookup: lookup).recover(in: .production)
        let count = try items().count
        #expect(restored == 0 && lookup.looked.isEmpty && count == 1)
    }

    @Test func onlyRebuildsBanksFromTheModeInUse() async throws {
        try await secrets.save("access-sandbox-bbb", for: .accessToken(itemID: "item-b"))
        let restored = await ConnectionRecovery(context: container.mainContext, secrets: secrets, lookup: FakeLookup()).recover(in: .production)
        let none = try items().isEmpty
        #expect(restored == 0 && none)
    }

    @Test func stillRebuildsWhenPlaidCantNameTheBank() async throws {
        try await secrets.save("access-production-ccc", for: .accessToken(itemID: "item-c"))
        let restored = await ConnectionRecovery(context: container.mainContext, secrets: secrets, lookup: FakeLookup()).recover(in: .production)
        #expect(restored == 1)
        #expect(try items().first?.institutionName == "Bank")
    }
}
