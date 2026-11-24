import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct RecurringSyncTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let plaid = FakePlaidData()
    let secrets = KeychainStore(service: "dev.moneta.tests.\(UUID().uuidString)")
    var engine: SyncEngine { SyncEngine(context: context, plaid: plaid, secrets: secrets) }
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    init() async throws {
        container = try MonetaStore.inMemory()
        container.mainContext.insert(PlaidItemRecord(itemID: "item", institutionID: "ins", institutionName: "Bank"))
        container.mainContext.insert(AccountRecord(accountID: "acc", itemID: "item", name: "Card", mask: "1", type: "credit"))
        for (id, amount, date) in [("n1", "15.49", "2026-10-29"), ("n2", "17.49", "2026-11-29")] {
            let t = TransactionRecord(transactionID: id, accountID: "acc", amount: Decimal(string: amount)!, date: date, merchantName: "Netflix", categoryPrimary: "ENTERTAINMENT")
            t.logoURL = "https://logo/netflix.png"
            container.mainContext.insert(t)
        }
        try container.mainContext.save()
        try await secrets.save("access-1", for: .accessToken(itemID: "item"))
        plaid.streams = [Self.netflix]
    }

    static let netflix: PlaidRecurringStream = {
        var s = PlaidRecurringStream(streamId: "s1", accountId: "acc", description: "NETFLIX", merchantName: "Netflix", frequency: "MONTHLY",
                                     lastAmount: .init(amount: Decimal(string: "17.49")!), predictedNextDate: "2026-12-29", status: "MATURE",
                                     isActive: true, personalFinanceCategory: PlaidCategory(primary: "ENTERTAINMENT", detailed: "ENTERTAINMENT_TV_AND_MOVIES"),
                                     transactionIds: ["n1", "n2"])
        s.direction = .outflow
        return s
    }()

    private func streams() throws -> [RecurringStreamRecord] { try context.fetch(FetchDescriptor<RecurringStreamRecord>()) }

    @Test func storesStreamsWithPreviousAmountAndLogo() async throws {
        _ = await engine.syncRecurring(now: now)
        let s = try #require(try streams().first)
        #expect(s.merchantName == "Netflix" && s.lastAmount == dec("17.49") && s.previousAmount == dec("15.49"))
        #expect(s.predictedNextDate == "2026-12-29" && s.categoryDetailed == "ENTERTAINMENT_TV_AND_MOVIES" && s.logoURL == "https://logo/netflix.png")
        #expect(try context.fetch(FetchDescriptor<PlaidItemRecord>()).first?.recurringFetchedAt == now)
    }

    @Test func skipsWhenFetchedWithinTwelveHours() async throws {
        _ = await engine.syncRecurring(now: now)
        plaid.streams = []
        _ = await engine.syncRecurring(now: now.addingTimeInterval(11 * 3600))
        #expect(try streams().count == 1)
    }

    @Test func refetchesAfterTwelveHoursOrWhenForced() async throws {
        _ = await engine.syncRecurring(now: now)
        plaid.streams = []
        _ = await engine.syncRecurring(now: now.addingTimeInterval(60), force: true)
        #expect(try streams().isEmpty)
    }

    @Test func streamsPlaidNoLongerReturnsAreRemovedButEditsStay() async throws {
        _ = await engine.syncRecurring(now: now)
        try Ledger(context: context).setStreamKind(.bill, for: "s1")
        plaid.streams = []
        _ = await engine.syncRecurring(now: now, force: true)
        #expect(try streams().isEmpty)
        #expect(try context.fetch(FetchDescriptor<RecurringEditRecord>()).count == 1)
    }
}
