import Foundation
import Observation
import SwiftData

/// Owns the app's dependencies and shared state (E-9). Screens read through `ledger`
/// and re-read when `revision` changes.
@MainActor @Observable
final class AppModel {
    let settings: AppSettings
    let secrets: SecretStore
    @ObservationIgnored private let storeBase: URL
    @ObservationIgnored private let plaidOverride: PlaidDataSource?
    @ObservationIgnored private let inMemory: Bool

    private(set) var container: ModelContainer
    /// Bumped after every sync or edit so screens refresh.
    private(set) var revision = 0
    /// E-15: true until the first load finishes; screens show skeletons meanwhile.
    private(set) var isFirstLoad = true
    private(set) var isSyncing = false
    private(set) var lastSynced: Date?
    /// S-8: a short, non-blocking message when something went wrong.
    var syncMessage: String?

    /// True when the real store couldn't open and the app is running on memory (S-6).
    var isUsingFallbackStore: Bool { inMemory }

    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }

    init(settings: AppSettings, secrets: SecretStore, storeBase: URL = StoreLocation.defaultBase,
         plaidOverride: PlaidDataSource? = nil, inMemory: Bool = false) throws {
        self.settings = settings
        self.secrets = secrets
        self.storeBase = storeBase
        self.plaidOverride = plaidOverride
        self.inMemory = inMemory
        container = inMemory ? try MonetaStore.inMemory() : try StoreLocation.openContainer(for: settings.environment, in: storeBase)
    }

    /// PL-2: each mode has its own data.
    func switchEnvironment(to environment: PlaidEnvironment) throws {
        settings.environment = environment
        container = inMemory ? try MonetaStore.inMemory() : try StoreLocation.openContainer(for: environment, in: storeBase)
        revision += 1
    }

    func didEdit() { revision += 1 }

    @ObservationIgnored private var cached: (revision: Int, cards: [Card], transactions: [CardTransaction])?

    /// Cards and transactions, read from the store once per revision. Screens redraw on every
    /// state change (each step of an animation, say), and re-reading every transaction each
    /// time stalls the main thread long enough to drop frames.
    func snapshot() -> (cards: [Card], transactions: [CardTransaction]) {
        if let cached, cached.revision == revision { return (cached.cards, cached.transactions) }
        let cards = (try? ledger.cards()) ?? [], transactions = (try? ledger.transactions()) ?? []
        cached = (revision, cards, transactions)
        return (cards, transactions)
    }

    // MARK: Plaid

    func saveKeys(_ credentials: PlaidCredentials) async throws {
        try await secrets.save(credentials.clientID, for: .plaidClientID(settings.environment))
        try await secrets.save(credentials.secret, for: .plaidSecret(settings.environment))
    }

    func hasKeys() async -> Bool { await plaidClient() != nil }

    func plaidClient() async -> PlaidClient? {
        let env = settings.environment
        guard let id = try? await secrets.read(.plaidClientID(env)), let secret = try? await secrets.read(.plaidSecret(env)) else { return nil }
        return PlaidClient(environment: env, credentials: PlaidCredentials(clientID: id, secret: secret))
    }

    private func dataSource() async -> PlaidDataSource? {
        if let plaidOverride { return plaidOverride }
        return await plaidClient()
    }

    // MARK: Sync (S-1)

    func refresh(forceRecurring: Bool = false) async {
        guard !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false; isFirstLoad = false; revision += 1 }
        guard let plaid = await dataSource() else { return }
        let engine = SyncEngine(context: context, plaid: plaid, secrets: secrets)
        let transactions = await engine.syncTransactions()
        let recurring = await engine.syncRecurring(force: forceRecurring)
        let failures = transactions.failures + recurring.failures
        // Transactions and recurring each report a failing bank, so count banks, not reports.
        let banks = Set(failures.map(\.itemID)).count
        syncMessage = banks == 0 ? nil : Self.syncFailureMessage(count: banks)
        lastSynced = .now
    }

    /// Names the fix, not just the failure: pulling down on Wallet syncs again.
    static func syncFailureMessage(count: Int) -> String {
        "Couldn't update \(count) \(count == 1 ? "bank" : "banks"). Pull down to try again."
    }

    /// S-4: opening Recurring refreshes streams when they're more than 12 hours old.
    func refreshRecurringIfStale() async {
        guard let plaid = await dataSource() else { return }
        _ = await SyncEngine(context: context, plaid: plaid, secrets: secrets).syncRecurring()
        revision += 1
    }

    /// S-5.
    func checkBanksNow() async {
        guard let plaid = await dataSource() else { return }
        await SyncEngine(context: context, plaid: plaid, secrets: secrets).refreshFromBanks()
        await refresh()
    }
}
