import Foundation

/// BR-6: how a budget (or all budgets together) is doing this month.
/// Drives the banner color: green, orange, red.
enum BudgetHealth: String, Codable, Sendable {
    case onTrack
    case spendingFast
    case over

    /// Spending this far above pace still counts as on track.
    static let paceTolerance: Decimal = 1.05

    init(spent: Decimal, available: Decimal, pace: Decimal) {
        if spent > available {
            self = .over
        } else if spent > pace * Self.paceTolerance {
            self = .spendingFast
        } else {
            self = .onTrack
        }
    }
}
