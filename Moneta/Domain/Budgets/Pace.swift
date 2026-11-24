import Foundation

/// Where spending "should" be today, and how much can be spent per day.
/// Dates are interpreted in `calendar`'s time zone (BR-7), so callers pass the
/// phone's calendar in the app and a fixed one in tests.
enum Pace {
    /// BR-4: available × (day of month ÷ days in month).
    static func paceForToday(available: Decimal, on date: Date, calendar: Calendar) -> Decimal {
        let (day, length) = position(of: date, calendar: calendar)
        return available * Decimal(day) / Decimal(length)
    }

    /// BR-5: left ÷ days remaining including today. `nil` when nothing is left.
    static func dailyAllowance(left: Decimal, on date: Date, calendar: Calendar) -> Decimal? {
        guard left > 0 else { return nil }
        return left / Decimal(daysRemaining(on: date, calendar: calendar))
    }

    /// Days left in the month, counting today.
    static func daysRemaining(on date: Date, calendar: Calendar) -> Int {
        let (day, length) = position(of: date, calendar: calendar)
        return length - day + 1
    }

    private static func position(of date: Date, calendar: Calendar) -> (day: Int, length: Int) {
        let day = calendar.component(.day, from: date)
        let length = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        return (day, length)
    }
}
