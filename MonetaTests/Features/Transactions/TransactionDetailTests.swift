import Foundation
import Testing
@testable import Moneta

struct TransactionDetailTests {
    let status = BudgetStatus(category: .foodAndDrink, month: MonthKey(year: 2026, month: 11), budget: 500, carriedIn: 38, available: 538, spent: 412, pace: 412)

    @Test func budgetImpactShowsLeftAndShare() {
        let impact = BudgetImpact(amount: dec("64.21"), status: status)
        #expect(impact.left == 126)
        #expect(impact.sharePercent == 12)
        #expect(abs(impact.spentFraction - 412.0 / 538) < 0.0001)
        #expect(abs(impact.purchaseFraction - 64.21 / 538) < 0.0001)
    }

    @Test func refundsHaveNoShare() {
        #expect(BudgetImpact(amount: -10, status: status).sharePercent == 0)
    }

    @Test func dateLineIncludesPending() {
        #expect(TransactionDetailText.dateLine(date: LocalDate("2026-11-23")!, today: LocalDate("2026-11-23")!, pending: true) == "Today · Pending")
        #expect(TransactionDetailText.dateLine(date: LocalDate("2026-11-21")!, today: LocalDate("2026-11-23")!, pending: false) == "Saturday, Nov 21")
    }
}
