import Foundation

/// T-4: how a purchase sits in its category's budget.
struct BudgetImpact {
    let amount: Decimal
    let status: BudgetStatus

    var left: Decimal { status.left }
    var spentFraction: Double { Progress.fraction(spent: status.spent, of: status.available) }
    var purchaseFraction: Double { amount > 0 ? Progress.fraction(spent: amount, of: status.available) : 0 }
    /// "This purchase used N% of the month's budget", rounded.
    var sharePercent: Int { Int((purchaseFraction * 100).rounded()) }
}

enum TransactionDetailText {
    static func dateLine(date: LocalDate, today: LocalDate, pending: Bool) -> String {
        DayGroup.label(for: date, today: today) + (pending ? " · Pending" : "")
    }
}
