import Foundation
import Testing
@testable import Moneta

/// BR-4 pace for today and BR-5 daily allowance.
struct PaceTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    // MARK: BR-4

    @Test func paceIsProportionalToDayOfMonth() {
        #expect(Pace.paceForToday(available: 300, on: date(2026, 11, 10), calendar: calendar) == 100)
    }

    @Test func paceOnLastDayIsFullAvailable() {
        #expect(Pace.paceForToday(available: 538, on: date(2026, 11, 30), calendar: calendar) == 538)
    }

    @Test func paceUsesLeapFebruaryLength() {
        #expect(Pace.paceForToday(available: 290, on: date(2028, 2, 10), calendar: calendar) == 100)
    }

    @Test func paceUsesCalendarTimeZone() {
        // 11:30pm Nov 9 in New York is already Nov 10 in UTC; the phone's zone wins (BR-7).
        #expect(Pace.paceForToday(available: 300, on: date(2026, 11, 9, hour: 23), calendar: calendar) == 90)
    }

    // MARK: BR-5

    @Test func dailyAllowanceCountsTodayAsRemaining() {
        // Nov 23 → 8 days left including today.
        #expect(Pace.dailyAllowance(left: 400, on: date(2026, 11, 23), calendar: calendar) == 50)
    }

    @Test func dailyAllowanceOnLastDayIsEverythingLeft() {
        #expect(Pace.dailyAllowance(left: 64, on: date(2026, 11, 30), calendar: calendar) == 64)
    }

    @Test func noDailyAllowanceWhenNothingLeft() {
        #expect(Pace.dailyAllowance(left: 0, on: date(2026, 11, 23), calendar: calendar) == nil)
        #expect(Pace.dailyAllowance(left: -18, on: date(2026, 11, 23), calendar: calendar) == nil)
    }

    @Test func daysRemainingIncludesToday() {
        #expect(Pace.daysRemaining(on: date(2026, 11, 23), calendar: calendar) == 8)
        #expect(Pace.daysRemaining(on: date(2026, 2, 1), calendar: calendar) == 28)
    }
}
