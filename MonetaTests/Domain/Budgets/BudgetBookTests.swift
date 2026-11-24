import Foundation
import Testing
@testable import Moneta

struct BudgetBookTests {
    let today = LocalDate(year: 2026, month: 11, day: 23)
    var nov: MonthKey { today.monthKey }

    func t(_ amount: String, _ category: CategoryID, card: String = "a", date: String = "2026-11-10") -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: card, amount: dec(amount), date: LocalDate(date)!, merchantName: "M", category: category)
    }

    @Test func statusesUseEachMonthsSpendingForRollover() {
        let oct = nov.previous
        let plan = BudgetPlan(category: .foodAndDrink, startMonth: oct, amounts: [oct: 500], modes: [oct: .rollOverAll])
        let book = BudgetBook(plans: [plan], transactions: [t("462", .foodAndDrink, date: "2026-10-05"), t("100", .foodAndDrink)], excludedAccounts: [], today: today)
        let s = book.status(for: .foodAndDrink, in: nov)!
        #expect(s.carriedIn == 38 && s.available == 538 && s.spent == 100)
        #expect(book.totals(in: nov).left == 438)
    }

    @Test func excludedCardsDoNotCount() {
        let plan = BudgetPlan(category: .foodAndDrink, startMonth: nov, amounts: [nov: 100], modes: [nov: .rollOverAll])
        let book = BudgetBook(plans: [plan], transactions: [t("30", .foodAndDrink, card: "work"), t("10", .foodAndDrink)], excludedAccounts: ["work"], today: today)
        #expect(book.status(for: .foodAndDrink, in: nov)?.spent == 10)
    }

    @Test func noStatusWithoutABudget() {
        #expect(BudgetBook(plans: [], transactions: [], excludedAccounts: [], today: today).status(for: .travel, in: nov) == nil)
    }
}
