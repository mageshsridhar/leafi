import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct SampleSeederTests {
    @Test func seedsCardsTransactionsBudgetsAndStreams() throws {
        let container = try MonetaStore.inMemory()
        let today = LocalDate(year: 2026, month: 11, day: 23)
        try SampleSeeder.seed(container.mainContext, today: today)
        let ledger = Ledger(context: container.mainContext)
        #expect(try ledger.cards().count == 4)
        #expect(try ledger.budgetPlans().count == 6)
        #expect(try ledger.recurringStreams().count >= 5)
        let thisMonth = try ledger.transactions().filter { $0.effectiveDate.monthKey == today.monthKey }
        #expect(thisMonth.count >= 20)
        #expect(thisMonth.allSatisfy { $0.effectiveDate <= today })
    }

    @Test func seedingTwiceDoesNotDuplicate() throws {
        let container = try MonetaStore.inMemory()
        let today = LocalDate(year: 2026, month: 11, day: 23)
        try SampleSeeder.seed(container.mainContext, today: today)
        try SampleSeeder.seed(container.mainContext, today: today)
        #expect(try Ledger(context: container.mainContext).cards().count == 4)
    }

    @Test func tabsAreWalletBudgetsAnalytics() {
        #expect(AppTab.allCases.map(\.title) == ["Wallet", "Budgets", "Analytics", "Settings"])
    }
}
