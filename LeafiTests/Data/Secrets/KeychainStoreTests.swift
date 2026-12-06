import Foundation
import Testing
@testable import Leafi

struct KeychainStoreTests {
    /// A unique service per test keeps tests independent.
    private let store = KeychainStore(service: "dev.leafi.tests.\(UUID().uuidString)")

    @Test func savesReadsAndDeletes() async throws {
        #expect(try await store.read(.accessToken(itemID: "item")) == nil)
        try await store.save("access-sandbox-123", for: .accessToken(itemID: "item"))
        #expect(try await store.read(.accessToken(itemID: "item")) == "access-sandbox-123")
        try await store.delete(.accessToken(itemID: "item"))
        #expect(try await store.read(.accessToken(itemID: "item")) == nil)
    }

    @Test func overwritesExistingValues() async throws {
        try await store.save("old", for: .plaidSecret(.sandbox))
        try await store.save("new", for: .plaidSecret(.sandbox))
        #expect(try await store.read(.plaidSecret(.sandbox)) == "new")
    }

    @Test func keysForEachEnvironmentAreSeparate() async throws {
        try await store.save("sandbox-id", for: .plaidClientID(.sandbox))
        #expect(try await store.read(.plaidClientID(.production)) == nil)
    }

    @Test func deletingAMissingValueIsFine() async throws {
        try await store.delete(.accessToken(itemID: "never-saved"))
    }

    @Test func keyNamesAreStable() {
        #expect(SecretKey.accessToken(itemID: "abc").account == "plaid.accessToken.abc")
        #expect(SecretKey.plaidClientID(.production).account == "plaid.production.clientID")
        #expect(SecretKey.plaidSecret(.sandbox).account == "plaid.sandbox.secret")
    }

    /// Lists the banks whose access keys are saved (for rebuilding lost connections).
    @Test func listsSavedAccessKeys() async throws {
        try await store.save("access-sandbox-1", for: .accessToken(itemID: "item-1"))
        try await store.save("access-sandbox-2", for: .accessToken(itemID: "item-2"))
        try await store.save("client", for: .plaidClientID(.sandbox))
        #expect(try await store.accessTokenItemIDs().sorted() == ["item-1", "item-2"])
        try await store.delete(.accessToken(itemID: "item-1"))
        #expect(try await store.accessTokenItemIDs() == ["item-2"])
    }
}
