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
    @ObservationIgnored private var inMemory: Bool
    /// Running on temporary storage because the real store couldn't open, as opposed to an
    /// in-memory store on purpose (sample data).
    private(set) var isUsingFallbackStore: Bool

    private(set) var container: ModelContainer
    /// Bumped after every sync or edit so screens refresh.
    private(set) var revision = 0
    /// E-15: true until the first load finishes; screens show skeletons meanwhile.
    private(set) var isFirstLoad = true
    private(set) var isSyncing = false
    private(set) var lastSynced: Date?
    /// S-8: a short, non-blocking message when something went wrong.
    var syncMessage: String?

    var context: ModelContext { container.mainContext }
    var ledger: Ledger { Ledger(context: context) }

    init(settings: AppSettings, secrets: SecretStore, storeBase: URL = StoreLocation.defaultBase,
         plaidOverride: PlaidDataSource? = nil, inMemory: Bool = false, fallback: Bool = false) throws {
        self.settings = settings
        self.secrets = secrets
        self.storeBase = storeBase
        self.plaidOverride = plaidOverride
        self.inMemory = inMemory
        self.isUsingFallbackStore = fallback
        container = inMemory ? try LeafiStore.inMemory() : try StoreLocation.openContainer(for: settings.environment, in: storeBase)
    }

    /// PL-2: each mode has its own data.
    func switchEnvironment(to environment: PlaidEnvironment) throws {
        settings.environment = environment
        cachedPlaidClient = nil
        didRunRecovery = false
        if isUsingFallbackStore, reopenRealStoreIfNeeded() { return }
        container = inMemory ? try LeafiStore.inMemory() : try StoreLocation.openContainer(for: environment, in: storeBase)
        revision += 1
    }

    /// S-6: when the app started on temporary storage, switches to the real store as soon as it
    /// opens (the phone unlocked, or the app came to the front), so nothing done from then on is
    /// lost. Returns true if it switched.
    @discardableResult
    func reopenRealStoreIfNeeded() -> Bool {
        guard isUsingFallbackStore, let real = try? StoreLocation.openContainer(for: settings.environment, in: storeBase) else { return false }
        container = real
        inMemory = false
        isUsingFallbackStore = false
        didRunRecovery = false
        revision += 1
        return true
    }

    func didEdit() { revision += 1 }

    // MARK: Revision-scoped caches (avoid redundant SwiftData fetches & O(T) scans across views)

    @ObservationIgnored private var cached: (revision: Int, cards: [Card], transactions: [CardTransaction])?
    @ObservationIgnored private var cachedCardCount: (revision: Int, count: Int)?
    @ObservationIgnored private var cachedCards: (revision: Int, cards: [Card])?
    @ObservationIgnored private var cachedPlans: (revision: Int, plans: [BudgetPlan])?
    @ObservationIgnored private var cachedStreams: (revision: Int, streams: [RecurringStream])?
    @ObservationIgnored private var cachedBankMeta: (revision: Int, logos: [String: Data], colors: [String: String])?
    @ObservationIgnored private var cachedBudgetBook: (revision: Int, today: LocalDate, book: BudgetBook)?
    @ObservationIgnored private var cachedAnalytics: (revision: Int, today: LocalDate, scope: AnalyticsScope, cardID: String?, excludeFixed: Bool, model: AnalyticsModel)?
    @ObservationIgnored private var cachedCardDetails: (revision: Int, today: LocalDate, models: [String: CardDetailModel])?
    @ObservationIgnored private var cachedWalletBase: (revision: Int, today: LocalDate, model: WalletModel)?
    @ObservationIgnored private var cachedWalletGroups: (revision: Int, filter: WalletFilter, search: String, groups: [DayGroup])?
    @ObservationIgnored private var cachedPlaidClient: (environment: PlaidEnvironment, client: PlaidClient)?
    @ObservationIgnored private var didRunRecovery = false

    /// Cards and transactions, read from the store once per revision. Screens redraw on every
    /// state change (each step of an animation, say), and re-reading every transaction each
    /// time stalls the main thread long enough to drop frames.
    func snapshot() -> (cards: [Card], transactions: [CardTransaction]) {
        if let cached, cached.revision == revision { return (cached.cards, cached.transactions) }
        let cards = cachedCards?.revision == revision ? cachedCards!.cards : ((try? ledger.cards()) ?? [])
        let transactions = (try? ledger.transactions()) ?? []
        cachedCards = (revision, cards)
        cachedCardCount = (revision, cards.count)
        cached = (revision, cards, transactions)
        return (cards, transactions)
    }

    /// Lightweight card count (`COUNT(*)`) without loading transactions.
    func cardCount() -> Int {
        if let cachedCardCount, cachedCardCount.revision == revision { return cachedCardCount.count }
        let count = (try? ledger.cardCount()) ?? 0
        cachedCardCount = (revision, count)
        return count
    }

    func cachedCardsList() -> [Card] {
        if let cachedCards, cachedCards.revision == revision { return cachedCards.cards }
        let cards = (try? ledger.cards()) ?? []
        cachedCards = (revision, cards)
        cachedCardCount = (revision, cards.count)
        return cards
    }

    func cachedBudgetPlans() -> [BudgetPlan] {
        if let cachedPlans, cachedPlans.revision == revision { return cachedPlans.plans }
        let plans = (try? ledger.budgetPlans()) ?? []
        cachedPlans = (revision, plans)
        return plans
    }

    func cachedRecurringStreams() -> [RecurringStream] {
        if let cachedStreams, cachedStreams.revision == revision { return cachedStreams.streams }
        let streams = (try? ledger.recurringStreams()) ?? []
        cachedStreams = (revision, streams)
        return streams
    }

    func bankLogo(for itemID: String) -> Data? {
        bankMetadata().logos[itemID]
    }

    func bankPrimaryColor(for itemID: String) -> String? {
        bankMetadata().colors[itemID]
    }

    private func bankMetadata() -> (logos: [String: Data], colors: [String: String]) {
        if let cachedBankMeta, cachedBankMeta.revision == revision {
            return (cachedBankMeta.logos, cachedBankMeta.colors)
        }
        let meta = (try? ledger.bankMetadata()) ?? (logos: [:], colors: [:])
        cachedBankMeta = (revision, meta.logos, meta.colors)
        return meta
    }

    func budgetBook(today: LocalDate) -> BudgetBook {
        if let cachedBudgetBook, cachedBudgetBook.revision == revision, cachedBudgetBook.today == today {
            return cachedBudgetBook.book
        }
        let data = snapshot()
        let plans = cachedBudgetPlans()
        let excluded = Set(data.cards.filter { !$0.countsTowardBudgets }.map(\.id))
        let book = BudgetBook(plans: plans, transactions: data.transactions, excludedAccounts: excluded, today: today)
        cachedBudgetBook = (revision, today, book)
        return book
    }

    func analyticsModel(today: LocalDate, scope: AnalyticsScope? = nil, selectedCardID: String? = nil, excludeFixedRecurring: Bool = false) -> AnalyticsModel {
        let resolvedScope = scope ?? .month(today.monthKey)
        if let cachedAnalytics,
           cachedAnalytics.revision == revision,
           cachedAnalytics.today == today,
           cachedAnalytics.scope == resolvedScope,
           cachedAnalytics.cardID == selectedCardID,
           cachedAnalytics.excludeFixed == excludeFixedRecurring {
            return cachedAnalytics.model
        }
        let data = snapshot()
        let streams = cachedRecurringStreams()
        let model = AnalyticsModel(cards: data.cards, transactions: data.transactions, today: today,
                                   scope: resolvedScope, selectedCardID: selectedCardID,
                                   excludeFixedRecurring: excludeFixedRecurring, recurringStreams: streams)
        cachedAnalytics = (revision, today, resolvedScope, selectedCardID, excludeFixedRecurring, model)
        return model
    }

    func cardDetailModel(cardID: String, today: LocalDate) -> CardDetailModel {
        if let cached = cachedCardDetails, cached.revision == revision, cached.today == today, let existing = cached.models[cardID] {
            return existing
        }
        let data = snapshot()
        let model = CardDetailModel(cardID: cardID, transactions: data.transactions, today: today)
        if var existing = cachedCardDetails, existing.revision == revision, existing.today == today {
            existing.models[cardID] = model
            cachedCardDetails = existing
        } else {
            cachedCardDetails = (revision, today, [cardID: model])
        }
        return model
    }

    func walletModel(today: LocalDate, filter: WalletFilter, search: String) -> WalletModel {
        let base: WalletModel
        if let cached = cachedWalletBase, cached.revision == revision, cached.today == today {
            base = cached.model
        } else {
            let data = snapshot()
            let plans = Features.budgets ? cachedBudgetPlans() : []
            let created = WalletModel(cards: data.cards, transactions: data.transactions, plans: plans, today: today)
            cachedWalletBase = (revision, today, created)
            base = created
        }
        var copy = base
        copy.filter = filter
        copy.search = search
        return copy
    }

    func walletDayGroups(for model: WalletModel) -> [DayGroup] {
        if let cached = cachedWalletGroups,
           cached.revision == revision,
           cached.filter == model.filter,
           cached.search == model.search {
            return cached.groups
        }
        let groups = model.dayGroups
        cachedWalletGroups = (revision, model.filter, model.search, groups)
        return groups
    }

    // MARK: Plaid

    func saveKeys(_ credentials: PlaidCredentials) async throws {
        try await secrets.save(credentials.clientID, for: .plaidClientID(settings.environment))
        try await secrets.save(credentials.secret, for: .plaidSecret(settings.environment))
        cachedPlaidClient = (settings.environment, PlaidClient(environment: settings.environment, credentials: credentials))
    }

    func hasKeys() async -> Bool { await plaidClient() != nil }

    func plaidClient() async -> PlaidClient? {
        let env = settings.environment
        if let cached = cachedPlaidClient, cached.environment == env { return cached.client }
        guard let id = try? await secrets.read(.plaidClientID(env)), let secret = try? await secrets.read(.plaidSecret(env)) else { return nil }
        let client = PlaidClient(environment: env, credentials: PlaidCredentials(clientID: id, secret: secret))
        cachedPlaidClient = (env, client)
        return client
    }

    private func dataSource(resolvedClient: PlaidClient? = nil) async -> PlaidDataSource? {
        if let plaidOverride { return plaidOverride }
        if let resolvedClient { return resolvedClient }
        return await plaidClient()
    }

    // MARK: Sync (S-1)

    func refresh(forceRecurring: Bool = false) async {
        guard !isSyncing else { return }
        // Nothing synced into temporary storage would be kept: wait for the real store.
        if isUsingFallbackStore, !reopenRealStoreIfNeeded() { return }
        let wasFirstLoad = isFirstLoad
        isSyncing = true
        var didChange = false
        defer {
            isSyncing = false
            isFirstLoad = false
            if wasFirstLoad || didChange { revision += 1 }
        }
        // Post any due manual recurring expenses before checking Plaid credentials so manual-only
        // users also receive their scheduled expenses on launch and pull-to-refresh.
        if (try? ledger.materializeDueManualRecurring(through: LocalDate(.now, calendar: .current))) ?? 0 > 0 {
            didChange = true
        }
        // Resolve Plaid credentials once for both recovery and sync.
        let resolvedClient = await plaidClient()
        // Banks linked but forgotten (say, while on temporary storage) come back once per session.
        if !didRunRecovery, let client = resolvedClient {
            didRunRecovery = true
            let recovered = await ConnectionRecovery(context: context, secrets: secrets, lookup: client).recover(in: settings.environment)
            if recovered > 0 { didChange = true }
        }
        guard let plaid = await dataSource(resolvedClient: resolvedClient) else { return }
        let engine = SyncEngine(context: context, plaid: plaid, secrets: secrets)
        let transactions = await engine.syncTransactions()
        let recurring = await engine.syncRecurring(force: forceRecurring)
        if transactions.didChange || recurring.didChange { didChange = true }
        let failures = transactions.failures + recurring.failures
        // Transactions and recurring each report a failing bank, so count banks, not reports.
        let banks = Set(failures.map(\.itemID)).count
        syncMessage = banks == 0 ? nil : Self.syncFailureMessage(count: banks)
        lastSynced = .now
        if settings.smartAlerts {
            let data = snapshot()
            LocalAlerts.deliverNewAlerts(transactions: data.transactions, streams: cachedRecurringStreams(),
                                         today: LocalDate(.now, calendar: .current))
        }
    }

    /// Names the fix, not just the failure: pulling down on Wallet syncs again.
    static func syncFailureMessage(count: Int) -> String {
        "Couldn't update \(count) \(count == 1 ? "bank" : "banks"). Pull down to try again."
    }

    /// S-4: opening Recurring refreshes streams when they're more than 12 hours old.
    func refreshRecurringIfStale() async {
        guard !isSyncing else { return }
        guard let plaid = await dataSource() else { return }
        let report = await SyncEngine(context: context, plaid: plaid, secrets: secrets).syncRecurring()
        if report.didChange { revision += 1 }
    }

    /// S-5.
    func checkBanksNow() async {
        guard let plaid = await dataSource() else { return }
        await SyncEngine(context: context, plaid: plaid, secrets: secrets).refreshFromBanks()
        await refresh()
    }
}
