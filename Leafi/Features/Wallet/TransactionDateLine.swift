import Foundation

/// The third line of a transaction row: "Nov 22, 6:42 PM", or "Nov 22" when the bank gives no time.
enum TransactionDateLine {
    static func text(date: LocalDate, time: Date?, calendar: Calendar = .current) -> String {
        let day = MonthKey(year: date.year, month: date.month).shortName + " \(date.day)"
        guard let time else { return day }
        let comps = calendar.dateComponents([.hour, .minute], from: time)
        let hour = comps.hour ?? 0
        let minute = comps.minute ?? 0
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let mm = minute < 10 ? "0\(minute)" : "\(minute)"
        let period = hour < 12 ? "AM" : "PM"
        return "\(day), \(h12):\(mm) \(period)"
    }

    /// Plaid's ISO 8601 timestamps, with or without fractional seconds.
    static func parse(_ string: String?) -> Date? {
        guard let string else { return nil }
        if let fast = parseFastISO8601(string) { return fast }
        if let plain = try? Date(string, strategy: .iso8601) { return plain }
        return try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
    }

    /// Fast zero-allocation parser for `YYYY-MM-DDTHH:MM:SS(.fff...)?(Z|[+-]HH:?MM)`.
    private static func parseFastISO8601(_ string: String) -> Date? {
        let bytes = Array(string.utf8)
        let count = bytes.count
        guard count >= 20 else { return nil }
        @inline(__always) func digit(_ idx: Int) -> Int? {
            let b = bytes[idx]
            guard b >= 48 && b <= 57 else { return nil }
            return Int(b - 48)
        }
        guard bytes[4] == 45, bytes[7] == 45,
              bytes[10] == 84 || bytes[10] == 116 || bytes[10] == 32,
              bytes[13] == 58, bytes[16] == 58,
              let y1 = digit(0), let y2 = digit(1), let y3 = digit(2), let y4 = digit(3),
              let m1 = digit(5), let m2 = digit(6),
              let d1 = digit(8), let d2 = digit(9),
              let h1 = digit(11), let h2 = digit(12),
              let min1 = digit(14), let min2 = digit(15),
              let s1 = digit(17), let s2 = digit(18)
        else { return nil }

        let y = y1 * 1000 + y2 * 100 + y3 * 10 + y4
        let m = m1 * 10 + m2
        let d = d1 * 10 + d2
        let hour = h1 * 10 + h2
        let minute = min1 * 10 + min2
        let second = s1 * 10 + s2
        guard (1...12).contains(m), d >= 1, d <= MonthKey(year: y, month: m).numberOfDays,
              hour <= 23, minute <= 59, second <= 60 else { return nil }

        var idx = 19
        var fraction: Double = 0
        if idx < count && bytes[idx] == 46 { // '.'
            idx += 1
            var scale = 0.1
            var digits = 0
            while idx < count, let f = digit(idx) {
                fraction += Double(f) * scale
                scale *= 0.1
                idx += 1
                digits += 1
            }
            guard digits > 0 else { return nil }
        }

        var tzOffsetSeconds = 0
        guard idx < count else { return nil }
        let tzByte = bytes[idx]
        if tzByte == 90 || tzByte == 122 { // 'Z' or 'z'
            guard idx + 1 == count else { return nil }
        } else if tzByte == 43 || tzByte == 45 { // '+' or '-'
            let sign = tzByte == 43 ? 1 : -1
            idx += 1
            guard idx + 2 <= count, let th1 = digit(idx), let th2 = digit(idx + 1) else { return nil }
            idx += 2
            var tzMin = 0
            if idx < count {
                if bytes[idx] == 58 { idx += 1 }
                guard idx + 2 == count, let tm1 = digit(idx), let tm2 = digit(idx + 1) else { return nil }
                tzMin = tm1 * 10 + tm2
            }
            tzOffsetSeconds = sign * ((th1 * 10 + th2) * 3600 + tzMin * 60)
        } else {
            return nil
        }

        let days = LocalDate(year: y, month: m, day: d).daysSinceEpoch
        let seconds = Double(days * 86_400 + hour * 3600 + minute * 60 + second - tzOffsetSeconds) + fraction
        return Date(timeIntervalSince1970: seconds)
    }
}
