import Foundation

/// Figures for the Analytics tab (A-1 to A-3).
struct AnalyticsModel {
    let cards: [Card]
    let transactions: [CardTransaction]
    let plans: [BudgetPlan]
    let today: LocalDate

    private var month: MonthKey { today.monthKey }
    private var excluded: Set<String> { Set(cards.filter { !$0.countsTowardBudgets }.map(\.id)) }
    private var budgeted: Set<CategoryID> { Set(plans.map(\.category)) }
    private var book: BudgetBook { BudgetBook(plans: plans, transactions: transactions, excludedAccounts: excluded, today: today) }

    // A-1
    var totals: BudgetTotals { book.totals(in: month) }
    var daysLeft: Int { month.numberOfDays - today.day + 1 }
    var dailyAllowance: Decimal? { totals.left > 0 ? totals.left / Decimal(daysLeft) : nil }

    /// Running budgeted spending at the end of each day so far (A-1 sparkline, BR-2).
    var runningSpend: [Decimal] {
        var total: Decimal = 0
        return (1...today.day).map { day in
            total += spending(on: LocalDate(year: month.year, month: month.month, day: day))
            return total
        }
    }

    // A-2 This week (Mon–Sun), budgeted spending.
    struct Week { let days: [Decimal]; let todayIndex: Int; var total: Decimal { days.reduce(0, +) } }
    var thisWeek: Week {
        let monday = shift(today, by: -(weekdayIndex(today)))
        let days = (0..<7).map { offset -> Decimal in
            let d = shift(monday, by: offset)
            return d <= today ? spending(on: d) : 0
        }
        return Week(days: days, todayIndex: weekdayIndex(today))
    }

    // A-2 Top category
    struct Top { let category: CategoryID; let spent: Decimal; let left: Decimal; let carriedIn: Decimal; let share: Double }
    var topCategory: Top? {
        book.statuses(in: month).max { $0.spent < $1.spent }.map {
            Top(category: $0.category, spent: $0.spent, left: $0.left, carriedIn: $0.carriedIn, share: Progress.fraction(spent: $0.spent, of: $0.available))
        }
    }

    // A-2 By card (Wallet totals, A-3)
    struct CardShare: Hashable { let card: Card; let amount: Decimal }
    var byCard: [CardShare] {
        cards.map { c in CardShare(card: c, amount: Spending.walletTotal(transactions.filter { $0.accountID == c.id }, in: month)) }
    }

    // A-2 6 months (Wallet totals, A-3)
    var sixMonths: (months: [Decimal], average: Decimal) {
        var m = month
        var list: [Decimal] = []
        for _ in 0..<6 { list.insert(Spending.walletTotal(transactions, in: m), at: 0); m = m.previous }
        return (list, list.reduce(0, +) / Decimal(list.count))
    }

    private func spending(on day: LocalDate) -> Decimal {
        transactions.filter { $0.effectiveDate == day && budgeted.contains($0.category) && !$0.isExcludedFromBudgets && !excluded.contains($0.accountID) }
            .reduce(0) { $0 + $1.amount }
    }

    private static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    private func date(_ d: LocalDate) -> Date { Self.utc.date(from: DateComponents(year: d.year, month: d.month, day: d.day))! }
    private func shift(_ d: LocalDate, by days: Int) -> LocalDate { LocalDate(Self.utc.date(byAdding: .day, value: days, to: date(d))!, calendar: Self.utc) }
    /// Monday = 0 … Sunday = 6.
    private func weekdayIndex(_ d: LocalDate) -> Int { (Self.utc.component(.weekday, from: date(d)) + 5) % 7 }
}
