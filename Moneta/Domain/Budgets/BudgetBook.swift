import Foundation

/// All budgets with their spending, ready to ask "how is X doing in month M?".
/// Shared by Wallet, Budgets, Analytics and Transaction detail (E-7).
struct BudgetBook {
    let plans: [BudgetPlan]
    let transactions: [CardTransaction]
    /// Cards with "Count toward budgets" off (CL-3).
    let excludedAccounts: Set<String>
    let today: LocalDate

    func status(for category: CategoryID, in month: MonthKey) -> BudgetStatus? {
        plans.first { $0.category == category }.flatMap { status(for: $0, in: month) }
    }

    func statuses(in month: MonthKey) -> [BudgetStatus] {
        plans.compactMap { status(for: $0, in: month) }
    }

    func totals(in month: MonthKey) -> BudgetTotals { BudgetCalculator.overall(statuses(in: month)) }

    func history(for category: CategoryID, endingIn month: MonthKey, months: Int) -> [BudgetStatus] {
        guard let plan = plans.first(where: { $0.category == category }) else { return [] }
        return BudgetCalculator.history(for: plan, endingIn: month, months: months, spentByMonth: spentByMonth(plan, through: month), today: today)
    }

    private func status(for plan: BudgetPlan, in month: MonthKey) -> BudgetStatus? {
        BudgetCalculator.status(for: plan, in: month, spentByMonth: spentByMonth(plan, through: month), today: today)
    }

    private func spentByMonth(_ plan: BudgetPlan, through month: MonthKey) -> [MonthKey: Decimal] {
        var result: [MonthKey: Decimal] = [:]
        for m in MonthKey.range(from: plan.startMonth, through: month) {
            result[m] = Spending.budgeted(transactions, in: m, budgetedCategories: [plan.category], excludedAccounts: excludedAccounts)[plan.category] ?? 0
        }
        return result
    }
}
