import Foundation

/// Upcoming bills grouped for the timeline (R-3) and the next few for Wallet and Analytics (W-6, A-2).
enum Upcoming {
    struct Group: Hashable { let title: String; let streams: [RecurringStream] }

    /// Active outflows due today or later, soonest first.
    static func due(_ streams: [RecurringStream], today: LocalDate) -> [RecurringStream] {
        streams.filter { $0.isActiveOutflow && ($0.predictedNextDate.map { $0 >= today } ?? false) }
            .sorted { $0.predictedNextDate! < $1.predictedNextDate! }
    }

    static func next(_ count: Int, from streams: [RecurringStream], today: LocalDate) -> [RecurringStream] {
        Array(due(streams, today: today).prefix(count))
    }

    /// Weeks start on Monday: "This week" runs through Sunday, "Next week" the 7 days after.
    static func groups(_ streams: [RecurringStream], today: LocalDate) -> [Group] {
        let todayIndex = dayNumber(today)
        let daysToSunday = (7 - weekday(today)) % 7   // weekday: Monday = 1 … Sunday = 7
        let endOfWeek = todayIndex + daysToSunday, endOfNext = endOfWeek + 7
        var this: [RecurringStream] = [], next: [RecurringStream] = [], later: [RecurringStream] = []
        for s in due(streams, today: today) {
            let d = dayNumber(s.predictedNextDate!)
            if d <= endOfWeek { this.append(s) } else if d <= endOfNext { next.append(s) } else { later.append(s) }
        }
        return [Group(title: "This week", streams: this), Group(title: "Next week", streams: next), Group(title: "Later", streams: later)]
            .filter { !$0.streams.isEmpty }
    }

    /// ("THU", "26") for the timeline's date column.
    static func dayParts(_ day: LocalDate) -> (String, String) {
        (weekdayName(day).uppercased(), String(day.day))
    }

    static func shortDay(_ day: LocalDate, today: LocalDate) -> String {
        day == today ? "Today" : weekdayName(day)
    }

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        c.locale = Locale(identifier: "en_US")
        return c
    }()

    private static func date(_ d: LocalDate) -> Date { calendar.date(from: DateComponents(year: d.year, month: d.month, day: d.day))! }
    private static func dayNumber(_ d: LocalDate) -> Int { Int(date(d).timeIntervalSince1970 / 86_400) }
    private static func weekday(_ d: LocalDate) -> Int { (calendar.component(.weekday, from: date(d)) + 5) % 7 + 1 }
    private static func weekdayName(_ d: LocalDate) -> String { calendar.shortWeekdaySymbols[calendar.component(.weekday, from: date(d)) - 1] }
}

/// Navigation value for opening the Recurring page.
struct RecurringRoute: Hashable {}
