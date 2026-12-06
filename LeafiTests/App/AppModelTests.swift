import Foundation
import SwiftData
import Testing
@testable import Leafi

@MainActor
final class AppModelTests {
    deinit { try? FileManager.default.removeItem(at: base) }

    let base = FileManager.default.temporaryDirectory.appending(path: "leafi-app-\(UUID().uuidString)", directoryHint: .isDirectory)
    let settings = AppSettings(defaults: UserDefaults(suiteName: "dev.leafi.tests.\(UUID().uuidString)")!)
    let secrets = KeychainStore(service: "dev.leafi.tests.\(UUID().uuidString)")
    let plaid = FakePlaidData()

    func model() throws -> AppModel {
        try AppModel(settings: settings, secrets: secrets, storeBase: base, plaidOverride: plaid)
    }

    @Test func snapshotReadsTheStoreOncePerRevision() throws {
        let m = try model()
        m.context.insert(ManualCardRecord(cardID: "a", name: "A", mask: nil, colorHex: "#000000"))
        #expect(m.snapshot().cards.map(\.id) == ["a"])
        m.context.insert(ManualCardRecord(cardID: "b", name: "B", mask: nil, colorHex: "#000000"))
        #expect(m.snapshot().cards.count == 1)   // same revision: no re-read while screens animate
        m.didEdit()
        #expect(m.snapshot().cards.map(\.id).sorted() == ["a", "b"])
    }

    @Test func snapshotFollowsTheModeSwitch() throws {
        let m = try model()
        m.context.insert(ManualCardRecord(cardID: "a", name: "A", mask: nil, colorHex: "#000000"))
        #expect(m.snapshot().cards.count == 1)
        try m.switchEnvironment(to: .production)
        #expect(m.snapshot().cards.isEmpty)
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
        #expect(m.syncMessage == "Couldn't update 1 bank. Pull down to try again.")
        #expect(!m.isFirstLoad)
    }

    @Test func syncErrorSaysHowToRetry() {
        #expect(AppModel.syncFailureMessage(count: 1) == "Couldn't update 1 bank. Pull down to try again.")
        #expect(AppModel.syncFailureMessage(count: 3) == "Couldn't update 3 banks. Pull down to try again.")
    }

    /// If the app started on temporary storage (the store couldn't open, say the phone was locked
    /// during a background launch), it switches to the real store as soon as it can, so nothing done
    /// afterwards is lost.
    @Test func leavesTemporaryStorageForTheRealStoreWhenItCan() throws {
        let fallback = try AppModel(settings: settings, secrets: secrets, storeBase: base, plaidOverride: plaid, inMemory: true, fallback: true)
        #expect(fallback.isUsingFallbackStore)
        #expect(fallback.reopenRealStoreIfNeeded())
        #expect(!fallback.isUsingFallbackStore)
        fallback.context.insert(ManualCardRecord(cardID: "kept", name: "Kept", mask: nil, colorHex: "#000000"))
        try fallback.context.save()
        #expect(try model().snapshot().cards.map(\.id) == ["kept"])   // a fresh launch sees it
    }

    @Test func aSampleStoreInMemoryStaysInMemory() throws {
        let sample = try AppModel(settings: settings, secrets: secrets, storeBase: base, plaidOverride: plaid, inMemory: true)
        #expect(!sample.isUsingFallbackStore)
        #expect(!sample.reopenRealStoreIfNeeded())
    }

    /// Syncing into temporary storage would only be thrown away, so it waits for the real store.
    @Test func doesntSyncIntoTemporaryStorage() async throws {
        let fallback = try AppModel(settings: settings, secrets: secrets, storeBase: base, plaidOverride: plaid, inMemory: true, fallback: true)
        fallback.context.insert(PlaidItemRecord(itemID: "i", institutionID: "ins", institutionName: "Bank"))
        try await secrets.save("access-sandbox-x", for: .accessToken(itemID: "i"))
        await fallback.refresh()
        #expect(plaid.cursorsSent.isEmpty)
    }
}
