import Foundation

/// The third line of a transaction row: "Nov 22, 6:42 PM", or "Nov 22" when the bank gives no time.
enum TransactionDateLine {
    static func text(date: LocalDate, time: Date?, calendar: Calendar = .current) -> String {
        let day = MonthKey(year: date.year, month: date.month).shortName + " \(date.day)"
        guard let time else { return day }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.timeZone = calendar.timeZone
        f.dateFormat = "h:mm a"
        return "\(day), \(f.string(from: time))"
    }

    /// Plaid's ISO 8601 timestamps, with or without fractional seconds.
    static func parse(_ string: String?) -> Date? {
        guard let string else { return nil }
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: string) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: string)
    }
}
