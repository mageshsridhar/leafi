import Foundation

/// A calendar month, e.g. November 2026. Stored as "2026-11"; never change that format.
struct MonthKey: Hashable, Comparable, Codable, Sendable, Identifiable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init?(id: String) {
        guard let date = LocalDate(id + "-01") else { return nil }
        self = date.monthKey
    }

    var id: String { String(format: "%04d-%02d", year, month) }

    var next: MonthKey { month == 12 ? MonthKey(year: year + 1, month: 1) : MonthKey(year: year, month: month + 1) }
    var previous: MonthKey { month == 1 ? MonthKey(year: year - 1, month: 12) : MonthKey(year: year, month: month - 1) }

    var numberOfDays: Int {
        switch month {
        case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: 30
        default: 31
        }
    }

    /// Months from `start` through `end`, inclusive. Empty when `end` is before `start`.
    static func range(from start: MonthKey, through end: MonthKey) -> [MonthKey] {
        var result: [MonthKey] = []
        var m = start
        while m <= end { result.append(m); m = m.next }
        return result
    }

    static func < (a: MonthKey, b: MonthKey) -> Bool { (a.year, a.month) < (b.year, b.month) }
}
