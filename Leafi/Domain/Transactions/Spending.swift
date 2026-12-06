import Foundation

/// Spending totals (BR-1, BR-2).
enum Spending {
    /// BR-1: everything spent on linked cards in the month, minus refunds.
    /// Transfers, card payments and income are not spending.
    static func walletTotal(_ transactions: [CardTransaction], in month: MonthKey) -> Decimal {
        transactions
            .filter { $0.effectiveDate.monthKey == month && !CategoryID.nonSpending.contains($0.category) }
            .reduce(0) { $0 + $1.amount }
    }

    struct Slice: Hashable, Sendable { let category: CategoryID; let amount: Decimal }

    /// Spending by category in the month (BR-1 rules), largest first, refunds netted.
    /// Categories that net to zero or less are left out.
    static func byCategory(_ transactions: [CardTransaction], in month: MonthKey) -> [Slice] {
        Dictionary(grouping: transactions.filter { $0.effectiveDate.monthKey == month && !CategoryID.nonSpending.contains($0.category) },
                   by: \.category)
            .map { Slice(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .filter { $0.amount > 0 }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.category.rawValue < $1.category.rawValue }
    }

    /// BR-2: spending per budgeted category, skipping excluded transactions and cards
    /// with "Count toward budgets" off. Pending transactions and refunds count.
    static func budgeted(_ transactions: [CardTransaction], in month: MonthKey,
                         budgetedCategories: Set<CategoryID>, excludedAccounts: Set<String>) -> [CategoryID: Decimal] {
        var totals: [CategoryID: Decimal] = [:]
        for t in transactions where t.effectiveDate.monthKey == month
            && budgetedCategories.contains(t.category)
            && !t.isExcludedFromBudgets
            && !excludedAccounts.contains(t.accountID) {
            totals[t.category, default: 0] += t.amount
        }
        return totals
    }

    /// BR-2 summed across categories.
    static func budgetedTotal(_ transactions: [CardTransaction], in month: MonthKey,
                              budgetedCategories: Set<CategoryID>, excludedAccounts: Set<String>) -> Decimal {
        budgeted(transactions, in: month, budgetedCategories: budgetedCategories, excludedAccounts: excludedAccounts)
            .values.reduce(0, +)
    }
}
