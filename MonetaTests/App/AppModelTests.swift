import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
final class AppModelTests {
    deinit { try? FileManager.default.removeItem(at: base) }

    let base = FileManager.default.temporaryDirectory.appending(path: "moneta-app-\(UUID().uuidString)", directoryHint: .isDirectory)
    let settings = AppSettings(defaults: UserDefaults(suiteName: "dev.moneta.tests.\(UUID().uuidString)")!)
    let secrets = KeychainStore(service: "dev.moneta.tests.\(UUID().uuidString)")
    let plaid = FakePlaidData()

    func model() throws -> AppModel {
        try AppModel(settings: settings, secrets: secrets, storeBase: base, plaidOverride: plaid)
    }

    @Test func opensTheStoreForTheCurrentMode() throws {
        let m = try model()
        m.context.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try m.context.save()
        #expect(FileManager.default.fileExists(atPath: StoreLocation.storeURL(for: .sandbox, in: base).path()))
    }

    @Test func switchingModeOpensTheOtherStore() throws {
        let m = try model()
        m.context.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try m.context.save()
        try m.switchEnvironment(to: .production)
        #expect(settings.environment == .production)
        #expect(try m.context.fetch(FetchDescriptor<PlaidItemRecord>()).isEmpty)
        try m.switchEnvironment(to: .sandbox)
        #expect(try m.context.fetch(FetchDescriptor<PlaidItemRecord>()).count == 1)
    }

    @Test func plaidClientNeedsSavedKeys() async throws {
        let m = try AppModel(settings: settings, secrets: secrets, storeBase: base)
        #expect(await m.plaidClient() == nil)
        try await m.saveKeys(PlaidCredentials(clientID: "cid", secret: "sec"))
        #expect(await m.plaidClient()?.credentials == PlaidCredentials(clientID: "cid", secret: "sec"))
        #expect(await m.hasKeys())
    }

    @Test func firstLoadShowsSkeletonUntilSyncFinishes() async throws {
        let m = try model()
        #expect(m.isFirstLoad)
        let before = m.revision
        await m.refresh()
        #expect(!m.isFirstLoad)
        #expect(m.revision > before)
        #expect(m.lastSynced != nil)
    }

    @Test func syncErrorsAreShownButDoNotBlock() async throws {
        let m = try model()
        m.context.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try m.context.save()
        try await secrets.save("access", for: .accessToken(itemID: "i"))
        plaid.error = URLError(.notConnectedToInternet)
        await m.refresh()
        #expect(m.syncMessage != nil)
        #expect(!m.isFirstLoad)
    }
}
