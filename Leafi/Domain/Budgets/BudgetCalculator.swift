import Foundation

/// Turns budget settings and spending into month-by-month figures (BR-3, BR-4, BR-6).
enum BudgetCalculator {
    /// The budget's figures for `month`, or nil before the budget started.
    static func status(for plan: BudgetPlan, in month: MonthKey, spentByMonth: [MonthKey: Decimal],
                       today: LocalDate) -> BudgetStatus? {
        guard plan.startMonth <= month else { return nil }
        let sortedAmounts = plan.amounts.sorted { $0.key < $1.key }
        let sortedModes = plan.modes.sorted { $0.key < $1.key }
        var amtIdx = 0, modeIdx = 0
        var curBudget: Decimal = 0
        var curMode: RolloverMode = .rollOverAll
        var previous: (available: Decimal, spent: Decimal)?
        var current = plan.startMonth
        var lastBudget: Decimal = 0
        var lastAvailable: Decimal = 0
        var lastSpent: Decimal = 0

        while current <= month {
            while amtIdx < sortedAmounts.count && sortedAmounts[amtIdx].key <= current {
                curBudget = sortedAmounts[amtIdx].value
                amtIdx += 1
            }
            while modeIdx < sortedModes.count && sortedModes[modeIdx].key <= current {
                curMode = sortedModes[modeIdx].value
                modeIdx += 1
            }
            let spent = spentByMonth[current] ?? 0
            let carried = previous.map { Rollover.carry(leftover: $0.available - $0.spent, mode: curMode) } ?? 0
            let available = curBudget + carried
            previous = (available, spent)
            lastBudget = curBudget
            lastAvailable = available
            lastSpent = spent
            current = current.next
        }

        return BudgetStatus(category: plan.category, month: month, budget: lastBudget,
                            carriedIn: lastAvailable - lastBudget, available: lastAvailable, spent: lastSpent,
                            pace: pace(available: lastAvailable, month: month, today: today))
    }

    /// Up to `months` months ending in `end`, oldest first, skipping months before the budget started.
    static func history(for plan: BudgetPlan, endingIn end: MonthKey, months: Int,
                        spentByMonth: [MonthKey: Decimal], today: LocalDate) -> [BudgetStatus] {
        guard months > 0, plan.startMonth <= end else { return [] }
        let sortedAmounts = plan.amounts.sorted { $0.key < $1.key }
        let sortedModes = plan.modes.sorted { $0.key < $1.key }
        var amtIdx = 0, modeIdx = 0
        var curBudget: Decimal = 0
        var curMode: RolloverMode = .rollOverAll
        var previous: (available: Decimal, spent: Decimal)?

        // Compute the first month we actually need to emit (avoiding building BudgetStatus for older months).
        var windowStart = end
        for _ in 1..<months { windowStart = windowStart.previous }
        let emitFrom = max(plan.startMonth, windowStart)

        var result: [BudgetStatus] = []
        result.reserveCapacity(months)
        var current = plan.startMonth
        while current <= end {
            while amtIdx < sortedAmounts.count && sortedAmounts[amtIdx].key <= current {
                curBudget = sortedAmounts[amtIdx].value
                amtIdx += 1
            }
            while modeIdx < sortedModes.count && sortedModes[modeIdx].key <= current {
                curMode = sortedModes[modeIdx].value
                modeIdx += 1
            }
            let spent = spentByMonth[current] ?? 0
            let carried = previous.map { Rollover.carry(leftover: $0.available - $0.spent, mode: curMode) } ?? 0
            let available = curBudget + carried
            previous = (available, spent)
            if current >= emitFrom {
                result.append(BudgetStatus(category: plan.category, month: current, budget: curBudget,
                                           carriedIn: available - curBudget, available: available, spent: spent,
                                           pace: pace(available: available, month: current, today: today)))
            }
            current = current.next
        }
        return result
    }

    static func overall(_ statuses: [BudgetStatus]) -> BudgetTotals {
        var available: Decimal = 0, spent: Decimal = 0, carriedIn: Decimal = 0, pace: Decimal = 0
        for s in statuses {
            available += s.available
            spent += s.spent
            carriedIn += s.carriedIn
            pace += s.pace
        }
        return BudgetTotals(available: available, spent: spent, carriedIn: carriedIn, pace: pace)
    }

    /// BR-4 for the current month; past months are judged against the whole amount.
    private static func pace(available: Decimal, month: MonthKey, today: LocalDate) -> Decimal {
        guard month == today.monthKey else { return available }
        return available * Decimal(today.day) / Decimal(month.numberOfDays)
    }
}
