import Foundation

/// Figures for the Analytics tab (A-1 to A-3).
struct AnalyticsModel {
    let cards: [Card]
    let transactions: [CardTransaction]
    let today: LocalDate

    private var month: MonthKey { today.monthKey }

    // A-1 Header: everything spent this month (BR-1) and how it splits by category.
    var spent: Decimal { Spending.walletTotal(transactions, in: month) }
    var breakdown: [Spending.Slice] { Spending.byCategory(transactions, in: month) }

    // A-2 This week (Mon–Sun), all spending.
    struct Week { let days: [Decimal]; let todayIndex: Int; var total: Decimal { days.reduce(0, +) } }
    var thisWeek: Week {
        let monday = shift(today, by: -(weekdayIndex(today)))
        let days = (0..<7).map { offset -> Decimal in
            let d = shift(monday, by: offset)
            return d <= today ? spending(on: d) : 0
        }
        return Week(days: days, todayIndex: weekdayIndex(today))
    }

    // A-2 Top category, with its share of the month's spending.
    struct Top { let category: CategoryID; let spent: Decimal; let share: Double }
    var topCategory: Top? {
        let slices = breakdown
        let total = slices.reduce(0) { $0 + $1.amount }
        return slices.first.map { Top(category: $0.category, spent: $0.amount, share: Progress.fraction(spent: $0.amount, of: total)) }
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
        transactions.filter { $0.effectiveDate == day && !CategoryID.nonSpending.contains($0.category) }
            .reduce(0) { $0 + $1.amount }
    }

    private static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    private func date(_ d: LocalDate) -> Date { Self.utc.date(from: DateComponents(year: d.year, month: d.month, day: d.day))! }
    private func shift(_ d: LocalDate, by days: Int) -> LocalDate { LocalDate(Self.utc.date(byAdding: .day, value: days, to: date(d))!, calendar: Self.utc) }
    /// Monday = 0 … Sunday = 6.
    private func weekdayIndex(_ d: LocalDate) -> Int { (Self.utc.component(.weekday, from: date(d)) + 5) % 7 }
}
