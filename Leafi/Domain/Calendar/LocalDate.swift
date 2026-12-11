import Foundation

/// A calendar day with no time or time zone, e.g. Plaid's "2026-11-23".
struct LocalDate: Hashable, Comparable, Codable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses `yyyy-MM-dd`; returns nil for anything else or an impossible day.
    init?(_ string: String) {
        let utf8 = string.utf8
        guard utf8.count == 10 else { return nil }
        var i = utf8.startIndex
        @inline(__always) func digit() -> Int? {
            let b = utf8[i]
            utf8.formIndex(after: &i)
            guard b >= 48 && b <= 57 else { return nil }
            return Int(b - 48)
        }
        @inline(__always) func dash() -> Bool {
            let b = utf8[i]
            utf8.formIndex(after: &i)
            return b == 45
        }
        guard let y1 = digit(), let y2 = digit(), let y3 = digit(), let y4 = digit(),
              dash(),
              let m1 = digit(), let m2 = digit(),
              dash(),
              let d1 = digit(), let d2 = digit()
        else { return nil }
        let y = y1 * 1000 + y2 * 100 + y3 * 10 + y4
        let m = m1 * 10 + m2
        let d = d1 * 10 + d2
        guard (1...12).contains(m), d >= 1, d <= MonthKey(year: y, month: m).numberOfDays else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// The day `date` falls on in `calendar`'s time zone (BR-7).
    init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// Days since 1970-01-01 (proleptic Gregorian civil-to-days).
    var daysSinceEpoch: Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    init(daysSinceEpoch z0: Int) {
        let z = z0 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp + (mp < 10 ? 3 : -9)
        self.init(year: m <= 2 ? y + 1 : y, month: m, day: d)
    }

    /// Sunday = 0 … Saturday = 6.
    var weekdaySundayZero: Int { ((daysSinceEpoch + 4) % 7 + 7) % 7 }

    var isoString: String {
        let y = year < 1000 ? (year < 100 ? (year < 10 ? "000\(year)" : "00\(year)") : "0\(year)") : "\(year)"
        let m = month < 10 ? "0\(month)" : "\(month)"
        let d = day < 10 ? "0\(day)" : "\(day)"
        return "\(y)-\(m)-\(d)"
    }
    var monthKey: MonthKey { MonthKey(year: year, month: month) }

    static func < (a: LocalDate, b: LocalDate) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }
}
