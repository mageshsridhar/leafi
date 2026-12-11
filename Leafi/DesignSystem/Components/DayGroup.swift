import Foundation

/// Transactions for one day, newest days first, with the day's net total (W-5).
/// Within a day: pending first, then by merchant, so the order is stable.
struct DayGroup: Identifiable, Hashable {
    let day: LocalDate
    let transactions: [CardTransaction]
    /// Plaid sign: positive means more went out than came in.
    let net: Decimal
    var id: LocalDate { day }

    init(day: LocalDate, transactions: [CardTransaction], net: Decimal? = nil) {
        self.day = day
        self.transactions = transactions
        self.net = net ?? transactions.reduce(0) { $0 + $1.amount }
    }

    static func group(_ transactions: [CardTransaction]) -> [DayGroup] {
        var buckets: [LocalDate: (txns: [CardTransaction], net: Decimal)] = [:]
        buckets.reserveCapacity(min(transactions.count, 365))
        for t in transactions {
            if var entry = buckets[t.date] {
                entry.txns.append(t)
                entry.net += t.amount
                buckets[t.date] = entry
            } else {
                buckets[t.date] = ([t], t.amount)
            }
        }
        return buckets.map { day, entry in
            let sorted = entry.txns.count <= 1 ? entry.txns : entry.txns.sorted {
                if $0.isPending != $1.isPending { return $0.isPending }
                if $0.merchantName != $1.merchantName { return $0.merchantName < $1.merchantName }
                return $0.id < $1.id
            }
            return DayGroup(day: day, transactions: sorted, net: entry.net)
        }
        .sorted { $0.day > $1.day }
    }

    private static let weekdayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    /// "Today", "Yesterday", "Friday, Nov 21", or with the year when it isn't this year.
    static func label(for day: LocalDate, today: LocalDate) -> String {
        if day == today { return "Today" }
        if today.daysSinceEpoch - day.daysSinceEpoch == 1 { return "Yesterday" }
        let weekday = weekdayNames[day.weekdaySundayZero]
        let month = MonthKey(year: day.year, month: day.month).shortName
        return day.year == today.year ? "\(weekday), \(month) \(day.day)" : "\(weekday), \(month) \(day.day), \(day.year)"
    }
}

/// Bar fill amounts.
enum Progress {
    /// Fraction of a bar to fill, clamped to 0…1. A zero budget with spending reads as full.
    static func fraction(spent: Decimal, of total: Decimal) -> Double {
        guard total > 0 else { return spent > 0 ? 1 : 0 }
        let f = NSDecimalNumber(decimal: spent / total).doubleValue
        return min(1, max(0, f))
    }
}
