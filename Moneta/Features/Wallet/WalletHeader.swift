import CoreGraphics
import Foundation

enum WalletHeader {
    static func budgetTitle(left: Decimal) -> String { left < 0 ? "Over budgets" : "Left in budgets" }
    static func budgetAmount(left: Decimal) -> String { MoneyFormat.amount(left < 0 ? -left : left, cents: false) }

    /// Share of all budgets spent this month, for the summary ring.
    static func ringFraction(_ totals: BudgetTotals) -> Double { Progress.fraction(spent: totals.spent, of: totals.available) }

    /// The pinned bar's one-line summary.
    static func pinnedSummary(spent: Decimal, left: Decimal) -> String {
        "\(MoneyFormat.amount(spent)) spent · \(budgetAmount(left: left)) \(left < 0 ? "over" : "left")"
    }

    /// The filter pills pin (with the title, total and buttons) once the scrolling pills reach
    /// the pinned bar's pill row.
    static func isPinned(pillsTop: CGFloat, pinnedPillsTop: CGFloat) -> Bool { pillsTop <= pinnedPillsTop }
}
