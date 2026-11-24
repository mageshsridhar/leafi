import Foundation
import Testing
@testable import Moneta

/// BR-3: available(month) = budget(month) + carry(previous month).
struct RolloverTests {
    private func month(_ budget: Decimal, spent: Decimal, _ mode: RolloverMode = .rollOverAll) -> BudgetMonthInput {
        BudgetMonthInput(budget: budget, spent: spent, mode: mode)
    }

    @Test func firstMonthHasNoCarry() {
        #expect(Rollover.available(for: [month(500, spent: 0)]) == [500])
    }

    @Test func rollOverAllCarriesLeftover() {
        #expect(Rollover.available(for: [month(500, spent: 462), month(500, spent: 0)]) == [500, 538])
    }

    @Test func rollOverAllCarriesOverspendingAsNegative() {
        #expect(Rollover.available(for: [month(500, spent: 520), month(500, spent: 0)]) == [500, 480])
    }

    @Test func onlySavingsCarriesLeftover() {
        #expect(Rollover.available(for: [month(500, spent: 462), month(500, spent: 0, .onlySavings)]) == [500, 538])
    }

    @Test func onlySavingsDropsOverspending() {
        #expect(Rollover.available(for: [month(500, spent: 520), month(500, spent: 0, .onlySavings)]) == [500, 500])
    }

    @Test func dontRollIgnoresPreviousMonth() {
        #expect(Rollover.available(for: [month(500, spent: 100), month(500, spent: 0, .dontRoll)]) == [500, 500])
    }

    @Test func chainsAcrossMonths() {
        // Groceries Jun–Nov from the mockups.
        let months = [month(500, spent: 520), month(500, spent: 470), month(500, spent: 455),
                      month(500, spent: 505), month(500, spent: 512), month(500, spent: 412)]
        #expect(Rollover.available(for: months) == [500, 480, 510, 555, 550, 538])
    }

    @Test func modeChangeAppliesFromThatMonth() {
        let months = [month(500, spent: 400), month(500, spent: 400, .dontRoll), month(500, spent: 0)]
        // Month 2 ignores month 1's $100; month 3 rolls month 2's $100 again.
        #expect(Rollover.available(for: months) == [500, 500, 600])
    }

    @Test func budgetChangeAppliesFromThatMonth() {
        #expect(Rollover.available(for: [month(500, spent: 450), month(300, spent: 0)]) == [500, 350])
    }

    @Test func emptyHistoryHasNoMonths() {
        #expect(Rollover.available(for: []).isEmpty)
    }
}
