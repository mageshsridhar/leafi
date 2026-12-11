import Foundation

/// All budgets with their spending, ready to ask "how is X doing in month M?".
/// Shared by Wallet, Budgets, Analytics and Transaction detail (E-7).
struct BudgetBook {
    let plans: [BudgetPlan]
    let transactions: [CardTransaction]
    /// Cards with "Count toward budgets" off (CL-3).
    let excludedAccounts: Set<String>
    let today: LocalDate

    private let plansByCategory: [CategoryID: BudgetPlan]
    private let spentByCategoryAndMonth: [CategoryID: [MonthKey: Decimal]]

    init(plans: [BudgetPlan], transactions: [CardTransaction], excludedAccounts: Set<String>, today: LocalDate) {
        self.plans = plans
        self.transactions = transactions
        self.excludedAccounts = excludedAccounts
        self.today = today

        var byCat: [CategoryID: BudgetPlan] = [:]
        byCat.reserveCapacity(plans.count)
        for p in plans where byCat[p.category] == nil {
            byCat[p.category] = p
        }
        self.plansByCategory = byCat

        var spent: [CategoryID: [MonthKey: Decimal]] = [:]
        if !byCat.isEmpty {
            spent.reserveCapacity(byCat.count)
            for t in transactions where !t.isExcludedFromBudgets
                && !excludedAccounts.contains(t.accountID)
                && byCat[t.category] != nil {
                spent[t.category, default: [:]][t.effectiveDate.monthKey, default: 0] += t.amount
            }
        }
        self.spentByCategoryAndMonth = spent
    }

    func status(for category: CategoryID, in month: MonthKey) -> BudgetStatus? {
        plansByCategory[category].flatMap { status(for: $0, in: month) }
    }

    func statuses(in month: MonthKey) -> [BudgetStatus] {
        plans.compactMap { status(for: $0, in: month) }
    }

    func totals(in month: MonthKey) -> BudgetTotals { BudgetCalculator.overall(statuses(in: month)) }

    func history(for category: CategoryID, endingIn month: MonthKey, months: Int) -> [BudgetStatus] {
        guard let plan = plansByCategory[category] else { return [] }
        return BudgetCalculator.history(for: plan, endingIn: month, months: months,
                                        spentByMonth: spentByCategoryAndMonth[plan.category] ?? [:], today: today)
    }

    private func status(for plan: BudgetPlan, in month: MonthKey) -> BudgetStatus? {
        BudgetCalculator.status(for: plan, in: month,
                                spentByMonth: spentByCategoryAndMonth[plan.category] ?? [:], today: today)
    }
}
