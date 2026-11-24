import Foundation
import Testing
@testable import Moneta

struct UpcomingTests {
    // Monday, Nov 23, 2026
    let today = LocalDate(year: 2026, month: 11, day: 23)

    func s(_ id: String, next: String?, direction: RecurringDirection = .outflow, hidden: Bool = false, status: RecurringStatus = .mature) -> RecurringStream {
        RecurringStream(id: id, accountID: "a", merchantName: id, category: .entertainment, detailedCategory: nil, frequency: .monthly,
                        direction: direction, status: status, lastAmount: 10, previousAmount: nil,
                        predictedNextDate: next.flatMap(LocalDate.init), kindOverride: nil, isHidden: hidden, isTracked: false)
    }

    @Test func groupsByWeekStartingMonday() {
        let groups = Upcoming.groups([s("a", next: "2026-11-26"), s("b", next: "2026-11-29"), s("c", next: "2026-12-01"),
                                      s("d", next: "2026-12-06"), s("e", next: "2026-12-07")], today: today)
        #expect(groups.map(\.title) == ["This week", "Next week", "Later"])
        #expect(groups.map { $0.streams.map(\.id) } == [["a", "b"], ["c", "d"], ["e"]])
    }

    @Test func skipsInflowsHiddenUnconfirmedAndPastOrUndated() {
        let groups = Upcoming.groups([s("in", next: "2026-11-26", direction: .inflow), s("hidden", next: "2026-11-26", hidden: true),
                                      s("early", next: "2026-11-26", status: .earlyDetection), s("past", next: "2026-11-20"),
                                      s("none", next: nil), s("ok", next: "2026-11-23")], today: today)
        #expect(groups.flatMap(\.streams).map(\.id) == ["ok"])
    }

    @Test func nextBillsAreTheSoonestThree() {
        let next = Upcoming.next(3, from: [s("late", next: "2026-12-20"), s("soon", next: "2026-11-24"), s("mid", next: "2026-12-01"), s("x", next: "2026-12-10")], today: today)
        #expect(next.map(\.id) == ["soon", "mid", "x"])
    }

    @Test func daysUntilAndShortDates() {
        #expect(Upcoming.dayParts(LocalDate("2026-11-26")!) == ("THU", "26"))
        #expect(Upcoming.shortDay(LocalDate("2026-11-26")!, today: today) == "Thu")
        #expect(Upcoming.shortDay(LocalDate("2026-11-23")!, today: today) == "Today")
    }
}
