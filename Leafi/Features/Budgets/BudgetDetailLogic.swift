import Foundation

/// One month in the Budget detail chart (BD-2), heights scaled 0…1 to the largest value.
struct HistoryBar: Identifiable, Hashable {
    let label: String
    let availableHeight: Double
    let spentHeight: Double
    let isOver: Bool
    var id: String { label }

    static func bars(from history: [BudgetStatus]) -> [HistoryBar] {
        let peak = history.map { max($0.available, $0.spent) }.max() ?? 0
        return history.map { s in
            HistoryBar(label: s.month.shortName, availableHeight: Progress.fraction(spent: s.available, of: peak),
                       spentHeight: Progress.fraction(spent: s.spent, of: peak), isOver: s.spent > s.available)
        }
    }
}

enum BudgetDetailText {
    /// BD-1: "$412 of $538 · $500 budget + $38 rolled in".
    static func amountLine(_ s: BudgetStatus) -> String {
        let base = "\(MoneyFormat.amount(s.spent, cents: false)) of \(MoneyFormat.amount(s.available, cents: false))"
        guard s.carriedIn != 0 else { return base }
        let sign = s.carriedIn > 0 ? "+" : "−"
        let carried = MoneyFormat.amount(s.carriedIn < 0 ? -s.carriedIn : s.carriedIn, cents: false)
        return "\(base) · \(MoneyFormat.amount(s.budget, cents: false)) budget \(sign) \(carried) rolled in"
    }
}
