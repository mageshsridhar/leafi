import Foundation

/// What happens to a budget's leftover money at the end of a month (BD-3).
/// Raw values are stored, so never rename them.
enum RolloverMode: String, Codable, CaseIterable, Sendable {
    /// Carry leftover money and overspending into the next month.
    case rollOverAll
    /// Carry leftover money only; overspending is forgiven.
    case onlySavings
    /// Start every month at the budget amount.
    case dontRoll
}

/// One month of a budget's history.
/// `mode` is the rollover mode in effect for that month; it decides how the
/// previous month's leftover is carried into this one.
struct BudgetMonthInput: Equatable, Sendable {
    var budget: Decimal
    var spent: Decimal
    var mode: RolloverMode
}

/// BR-3: available(month) = budget(month) + carry(previous month).
enum Rollover {
    /// Available amount for each month, oldest first. The first month has no carry.
    static func available(for months: [BudgetMonthInput]) -> [Decimal] {
        var result: [Decimal] = []
        var previous: (available: Decimal, spent: Decimal)?
        for month in months {
            let carried = previous.map { carry(leftover: $0.available - $0.spent, mode: month.mode) } ?? 0
            let available = month.budget + carried
            result.append(available)
            previous = (available, month.spent)
        }
        return result
    }

    /// How much of a month's leftover (negative when overspent) moves into the next month.
    static func carry(leftover: Decimal, mode: RolloverMode) -> Decimal {
        switch mode {
        case .rollOverAll: leftover
        case .onlySavings: max(0, leftover)
        case .dontRoll: 0
        }
    }
}
