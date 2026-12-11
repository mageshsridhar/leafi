import Foundation

/// A budget's settings over time. Changes are keyed by the month they take effect (BD-3, BD-5),
/// so past months keep the amount and mode they had.
struct BudgetPlan: Hashable, Sendable {
    var category: CategoryID
    var startMonth: MonthKey
    /// Monthly amount, keyed by the month each change takes effect.
    var amounts: [MonthKey: Decimal]
    /// Rollover mode, keyed by the month each change takes effect.
    var modes: [MonthKey: RolloverMode]

    func amount(in month: MonthKey) -> Decimal { latest(amounts, atOrBefore: month) ?? 0 }
    func mode(in month: MonthKey) -> RolloverMode { latest(modes, atOrBefore: month) ?? .rollOverAll }

    private func latest<V>(_ changes: [MonthKey: V], atOrBefore month: MonthKey) -> V? {
        var bestKey: MonthKey?
        var bestValue: V?
        for (k, v) in changes where k <= month {
            if let current = bestKey {
                if k > current { bestKey = k; bestValue = v }
            } else {
                bestKey = k; bestValue = v
            }
        }
        return bestValue
    }
}

/// One budget in one month, ready to show.
struct BudgetStatus: Hashable, Sendable {
    var category: CategoryID
    var month: MonthKey
    var budget: Decimal
    var carriedIn: Decimal
    var available: Decimal
    var spent: Decimal
    var pace: Decimal
    var left: Decimal { available - spent }
    var health: BudgetHealth { BudgetHealth(spent: spent, available: available, pace: pace) }
}

/// All budgets together in one month (BU-1, A-1, V-6).
struct BudgetTotals: Hashable, Sendable {
    var available: Decimal
    var spent: Decimal
    var carriedIn: Decimal
    var pace: Decimal
    var left: Decimal { available - spent }
    var health: BudgetHealth { BudgetHealth(spent: spent, available: available, pace: pace) }
}
