import Foundation
import Testing
@testable import Moneta

struct BudgetsLogicTests {
    let nov = MonthKey(year: 2026, month: 11)

    @Test func monthSwitcherStopsAtTheCurrentMonth() {
        #expect(MonthSwitcher.canGoForward(from: nov, current: nov) == false)
        #expect(MonthSwitcher.canGoForward(from: nov.previous, current: nov))
        #expect(MonthSwitcher.canGoBack(from: nov, earliest: nov.previous))
        #expect(MonthSwitcher.canGoBack(from: nov.previous, earliest: nov.previous) == false)
    }

    @Test func parsesTypedAmounts() {
        #expect(NewBudgetForm.amount(from: "500") == 500)
        #expect(NewBudgetForm.amount(from: "1,250.50") == dec("1250.50"))
        #expect(NewBudgetForm.amount(from: "$80") == 80)
        #expect(NewBudgetForm.amount(from: "") == nil)
        #expect(NewBudgetForm.amount(from: "abc") == nil)
        #expect(NewBudgetForm.amount(from: "0") == nil)
        #expect(NewBudgetForm.amount(from: "-5") == nil)
    }

    @Test func offersOnlyCategoriesWithoutABudget() {
        let options = NewBudgetForm.availableCategories(existing: [.foodAndDrink, .travel])
        #expect(!options.contains(.foodAndDrink) && !options.contains(.travel))
        #expect(options.contains(.transportation))
        #expect(!options.contains(.income))
    }

    @Test func rolloverModesHaveLabels() {
        #expect(RolloverMode.allCases.map(\.label) == ["Roll over all", "Only savings", "Don't roll"])
    }

    @Test func rolloverChipText() {
        #expect(RolloverChip.text(for: 38) == "+$38")
        #expect(RolloverChip.text(for: -12) == "−$12")
        #expect(RolloverChip.text(for: 0) == nil)
    }
}
