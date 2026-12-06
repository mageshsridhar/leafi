import Foundation

/// Transactions for one day, newest days first, with the day's net total (W-5).
/// Within a day: pending first, then by merchant, so the order is stable.
struct DayGroup: Identifiable, Hashable {
    let day: LocalDate
    let transactions: [CardTransaction]
    var id: String { day.isoString }
    /// Plaid sign: positive means more went out than came in.
    var net: Decimal { transactions.reduce(0) { $0 + $1.amount } }

    static func group(_ transactions: [CardTransaction]) -> [DayGroup] {
        Dictionary(grouping: transactions, by: \.date)
            .map { DayGroup(day: $0.key, transactions: $0.value.sorted { ($0.isPending ? 0 : 1, $0.merchantName, $0.id) < ($1.isPending ? 0 : 1, $1.merchantName, $1.id) }) }
            .sorted { $0.day > $1.day }
    }

    /// "Today", "Yesterday", "Friday, Nov 21", or with the year when it isn't this year.
    static func label(for day: LocalDate, today: LocalDate) -> String {
        if day == today { return "Today" }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day))!
        let todayDate = calendar.date(from: DateComponents(year: today.year, month: today.month, day: today.day))!
        if calendar.dateComponents([.day], from: date, to: todayDate).day == 1 { return "Yesterday" }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "en_US")
        f.dateFormat = day.year == today.year ? "EEEE, MMM d" : "EEEE, MMM d, yyyy"
        return f.string(from: date)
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
