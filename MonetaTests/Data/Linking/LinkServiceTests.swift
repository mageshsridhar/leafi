import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct LinkServiceTests {
    final class FakeLinking: PlaidLinking, @unchecked Sendable {
        var results: [LinkResult] = [LinkResult(publicToken: "public-1", institutionID: "ins_1", institutionName: "First Bank")]
        var updatingTokens: [String?] = []
        func createLinkToken(updating accessToken: String?) async throws -> LinkToken {
            updatingTokens.append(accessToken)
            return LinkToken(linkToken: "link-1", hostedLinkURL: URL(string: "https://secure.plaid.com/hl/x")!)
        }
        func linkResults(for linkToken: String) async throws -> [LinkResult] { results }
        func exchange(publicToken: String) async throws -> LinkedItem { LinkedItem(accessToken: "access-\(publicToken)", itemID: "item-\(publicToken)") }
        func institution(id: String) async throws -> PlaidInstitution { PlaidInstitution(name: "First Bank", primaryColor: "#1f3fa8", logoPNG: Data([1, 2])) }
    }

    struct FakeWeb: WebAuthenticating {
        var outcome: Result<URL, Error> = .success(URL(string: "moneta://link-complete")!)
        func authenticate(url: URL, callbackScheme: String) async throws -> URL { try outcome.get() }
    }

    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let plaid = FakeLinking()
    let secrets = KeychainStore(service: "dev.moneta.tests.\(UUID().uuidString)")
    let settings: AppSettings

    init() throws {
        container = try MonetaStore.inMemory()
        let suite = "dev.moneta.tests.\(UUID().uuidString)"
        settings = AppSettings(defaults: UserDefaults(suiteName: suite)!)
    }

    func service(_ web: FakeWeb = FakeWeb()) -> LinkService {
        LinkService(context: context, plaid: plaid, secrets: secrets, settings: settings, web: web)
    }

    @Test func linkingStoresTheBankTokenAndCountsTheConnection() async throws {
        let outcome = try await service().addAccount()
        #expect(outcome == .linked(itemIDs: ["item-public-1"]))
        let item = try #require(try context.fetch(FetchDescriptor<PlaidItemRecord>()).first)
        #expect(item.institutionName == "First Bank" && item.primaryColorHex == "#1f3fa8" && item.logoPNG == Data([1, 2]))
        #expect(try await secrets.read(.accessToken(itemID: "item-public-1")) == "access-public-1")
        #expect(settings.connectionsUsed(in: .sandbox) == 1)
    }

    @Test func leavingEarlyChangesNothing() async throws {
        plaid.results = []
        #expect(try await service().addAccount() == .cancelled)
        #expect(try context.fetch(FetchDescriptor<PlaidItemRecord>()).isEmpty)
        #expect(settings.connectionsUsed(in: .sandbox) == 0)
    }

    @Test func closingTheSheetIsACancel() async throws {
        let outcome = try await service(FakeWeb(outcome: .failure(CancellationError()))).addAccount()
        #expect(outcome == .cancelled)
    }

    @Test func refusesAtTheConnectionLimit() async throws {
        for _ in 0..<10 { settings.recordNewConnection(in: .sandbox) }
        await #expect(throws: LinkError.connectionLimitReached) { try await service().addAccount() }
    }

    @Test func reconnectUsesUpdateModeAndDoesNotCount() async throws {
        let item = PlaidItemRecord(itemID: "item-1", institutionID: "ins_1", institutionName: "First Bank")
        item.needsAttention = true
        context.insert(item)
        try await secrets.save("access-old", for: .accessToken(itemID: "item-1"))
        try await service().reconnect(itemID: "item-1")
        #expect(plaid.updatingTokens == ["access-old"])
        #expect(item.needsAttention == false)
        #expect(settings.connectionsUsed(in: .sandbox) == 0)
    }
}
