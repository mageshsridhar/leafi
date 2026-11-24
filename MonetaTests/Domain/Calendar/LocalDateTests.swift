import Foundation
import Testing
@testable import Moneta

struct LocalDateTests {
    @Test func parsesPlaidDateStrings() {
        #expect(LocalDate("2026-11-23") == LocalDate(year: 2026, month: 11, day: 23))
        #expect(LocalDate("2026-1-3") == nil)
        #expect(LocalDate("not a date") == nil)
        #expect(LocalDate("2026-02-30") == nil)
    }

    @Test func formatsBackToPlaidStrings() {
        #expect(LocalDate(year: 2026, month: 3, day: 7).isoString == "2026-03-07")
    }

    @Test func ordersChronologically() {
        #expect(LocalDate("2026-10-31")! < LocalDate("2026-11-01")!)
        #expect(LocalDate("2025-12-31")! < LocalDate("2026-01-01")!)
    }

    @Test func knowsItsMonth() {
        #expect(LocalDate("2026-11-23")!.monthKey == MonthKey(year: 2026, month: 11))
    }

    @Test func todayUsesCalendarTimeZone() {
        var ny = Calendar(identifier: .gregorian); ny.timeZone = TimeZone(identifier: "America/New_York")!
        let lateEvening = ny.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 23))!
        #expect(LocalDate(lateEvening, calendar: ny) == LocalDate(year: 2026, month: 11, day: 9))
    }
}

struct MonthKeyTests {
    @Test func stepsAcrossYearBoundaries() {
        #expect(MonthKey(year: 2026, month: 12).next == MonthKey(year: 2027, month: 1))
        #expect(MonthKey(year: 2026, month: 1).previous == MonthKey(year: 2025, month: 12))
    }

    @Test func listsMonthsInRange() {
        let months = MonthKey.range(from: MonthKey(year: 2026, month: 11), through: MonthKey(year: 2027, month: 2))
        #expect(months.map(\.month) == [11, 12, 1, 2])
        #expect(MonthKey.range(from: MonthKey(year: 2026, month: 5), through: MonthKey(year: 2026, month: 4)).isEmpty)
    }

    @Test func knowsItsLength() {
        #expect(MonthKey(year: 2028, month: 2).numberOfDays == 29)
        #expect(MonthKey(year: 2026, month: 2).numberOfDays == 28)
        #expect(MonthKey(year: 2026, month: 11).numberOfDays == 30)
    }

    @Test func storesAsStableString() {
        #expect(MonthKey(year: 2026, month: 3).id == "2026-03")
        #expect(MonthKey(id: "2026-03") == MonthKey(year: 2026, month: 3))
    }
}
