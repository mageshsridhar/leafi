import Foundation
import Testing
@testable import Moneta

struct SpendingTests {
    private let nov = MonthKey(year: 2026, month: 11)

    private func txn(_ amount: Decimal, _ category: CategoryID = .foodAndDrink, date: String = "2026-11-10",
                     authorized: String? = nil, account: String = "card-1", pending: Bool = false,
                     excluded: Bool = false) -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: account, amount: amount, date: LocalDate(date)!,
                        authorizedDate: authorized.flatMap(LocalDate.init), merchantName: "M", category: category,
                        isPending: pending, isExcludedFromBudgets: excluded)
    }

    // MARK: Spending by category

    @Test func byCategoryIsLargestFirstWithRefundsNetted() {
        let t = [txn(40, .transportation), txn(100), txn(-20), txn(60, .generalMerchandise)]
        let slices = Spending.byCategory(t, in: nov)
        #expect(slices.map(\.category) == [.foodAndDrink, .generalMerchandise, .transportation])
        #expect(slices.map(\.amount) == [80, 60, 40])
    }

    @Test func byCategorySkipsOtherMonthsNonSpendingAndNetRefunds() {
        let t = [txn(50), txn(-2940, .income), txn(500, .loanPayments), txn(90, date: "2026-10-31"),
                 txn(10, .travel), txn(-25, .travel)]
        #expect(Spending.byCategory(t, in: nov) == [Spending.Slice(category: .foodAndDrink, amount: 50)])
    }

    // MARK: BR-1 wallet total

    @Test func walletTotalSumsOutflowsInTheMonth() {
        let t = [txn(dec("64.21")), txn(dec("6.50")), txn(dec("48.10"), .transportation)]
        #expect(Spending.walletTotal(t, in: nov) == dec("118.81"))
    }

    @Test func walletTotalSubtractsRefunds() {
        #expect(Spending.walletTotal([txn(100), txn(-30)], in: nov) == 70)
    }

    @Test func walletTotalIgnoresTransfersCardPaymentsAndIncome() {
        let t = [txn(50), txn(1000, .transferOut), txn(-1000, .transferIn), txn(500, .loanPayments), txn(-2940, .income)]
        #expect(Spending.walletTotal(t, in: nov) == 50)
    }

    @Test func walletTotalOnlyCountsTheMonth() {
        #expect(Spending.walletTotal([txn(10, date: "2026-10-31"), txn(20, date: "2026-11-01"), txn(40, date: "2026-12-01")], in: nov) == 20)
    }

    @Test func authorizedDateDecidesTheMonth() {
        // Bought Oct 31, posted Nov 2 → October (BR-7).
        #expect(Spending.walletTotal([txn(10, date: "2026-11-02", authorized: "2026-10-31")], in: nov) == 0)
    }

    @Test func walletTotalIncludesExcludedAndNonBudgetCards() {
        #expect(Spending.walletTotal([txn(10, excluded: true), txn(5, account: "work")], in: nov) == 15)
    }

    // MARK: BR-2 budgeted spending

    @Test func budgetedSpendingGroupsByBudgetedCategory() {
        let t = [txn(dec("64.21"), .foodAndDrink), txn(dec("6.50"), .foodAndDrink), txn(dec("48.10"), .transportation), txn(1850, .rentAndUtilities)]
        let result = Spending.budgeted(t, in: nov, budgetedCategories: [.foodAndDrink, .transportation], excludedAccounts: [])
        #expect(result == [.foodAndDrink: dec("70.71"), .transportation: dec("48.10")])
    }

    @Test func budgetedSpendingSkipsExcludedTransactionsAndCards() {
        let t = [txn(10), txn(20, excluded: true), txn(40, account: "work")]
        let result = Spending.budgeted(t, in: nov, budgetedCategories: [.foodAndDrink], excludedAccounts: ["work"])
        #expect(result == [.foodAndDrink: 10])
    }

    @Test func budgetedSpendingCountsPendingAndRefunds() {
        let t = [txn(50, pending: true), txn(-15)]
        #expect(Spending.budgeted(t, in: nov, budgetedCategories: [.foodAndDrink], excludedAccounts: []) == [.foodAndDrink: 35])
    }

    @Test func budgetedTotalAddsCategories() {
        let t = [txn(10, .foodAndDrink), txn(5, .transportation)]
        #expect(Spending.budgetedTotal(t, in: nov, budgetedCategories: [.foodAndDrink, .transportation], excludedAccounts: []) == 15)
    }
}
