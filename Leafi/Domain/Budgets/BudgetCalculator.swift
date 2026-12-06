import Foundation

/// Turns budget settings and spending into month-by-month figures (BR-3, BR-4, BR-6).
enum BudgetCalculator {
    /// The budget's figures for `month`, or nil before the budget started.
    static func status(for plan: BudgetPlan, in month: MonthKey, spentByMonth: [MonthKey: Decimal],
                       today: LocalDate) -> BudgetStatus? {
        history(for: plan, from: plan.startMonth, through: month, spentByMonth: spentByMonth, today: today).last
    }

    /// Up to `months` months ending in `end`, oldest first, skipping months before the budget started.
    static func history(for plan: BudgetPlan, endingIn end: MonthKey, months: Int,
                        spentByMonth: [MonthKey: Decimal], today: LocalDate) -> [BudgetStatus] {
        let all = history(for: plan, from: plan.startMonth, through: end, spentByMonth: spentByMonth, today: today)
        return Array(all.suffix(months))
    }

    static func overall(_ statuses: [BudgetStatus]) -> BudgetTotals {
        BudgetTotals(available: statuses.reduce(0) { $0 + $1.available },
                     spent: statuses.reduce(0) { $0 + $1.spent },
                     carriedIn: statuses.reduce(0) { $0 + $1.carriedIn },
                     pace: statuses.reduce(0) { $0 + $1.pace })
    }

    private static func history(for plan: BudgetPlan, from start: MonthKey, through end: MonthKey,
                                spentByMonth: [MonthKey: Decimal], today: LocalDate) -> [BudgetStatus] {
        let months = MonthKey.range(from: start, through: end)
        let inputs = months.map { BudgetMonthInput(budget: plan.amount(in: $0), spent: spentByMonth[$0] ?? 0, mode: plan.mode(in: $0)) }
        let available = Rollover.available(for: inputs)
        return zip(months, zip(inputs, available)).map { month, pair in
            let (input, available) = pair
            return BudgetStatus(category: plan.category, month: month, budget: input.budget,
                                carriedIn: available - input.budget, available: available, spent: input.spent,
                                pace: pace(available: available, month: month, today: today))
        }
    }

    /// BR-4 for the current month; past months are judged against the whole amount.
    private static func pace(available: Decimal, month: MonthKey, today: LocalDate) -> Decimal {
        guard month == today.monthKey else { return available }
        return available * Decimal(today.day) / Decimal(month.numberOfDays)
    }
}
