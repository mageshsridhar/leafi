import Foundation
import Testing
@testable import Moneta

struct DayGroupingTests {
    private let today = LocalDate(year: 2026, month: 11, day: 23)

    private func t(_ id: String, _ date: String, _ amount: Decimal) -> CardTransaction {
        CardTransaction(id: id, accountID: "a", amount: amount, date: LocalDate(date)!, merchantName: id, category: .other)
    }

    @Test func groupsNewestDayFirstWithNetTotals() {
        let groups = DayGroup.group([t("a", "2026-11-21", -2940), t("b", "2026-11-23", dec("64.21")), t("c", "2026-11-23", dec("6.50"))])
        #expect(groups.map(\.day) == [LocalDate("2026-11-23")!, LocalDate("2026-11-21")!])
        #expect(groups[0].transactions.map(\.id) == ["b", "c"])
        #expect(groups[0].net == dec("70.71"))
        #expect(groups[1].net == -2940)
    }

    @Test func labelsRecentDaysByName() {
        #expect(DayGroup.label(for: today, today: today) == "Today")
        #expect(DayGroup.label(for: LocalDate("2026-11-22")!, today: today) == "Yesterday")
        #expect(DayGroup.label(for: LocalDate("2026-11-21")!, today: today) == "Saturday, Nov 21")
        #expect(DayGroup.label(for: LocalDate("2025-12-31")!, today: today) == "Wednesday, Dec 31, 2025")
    }

    @Test func progressIsClampedForBars() {
        #expect(Progress.fraction(spent: 50, of: 200) == 0.25)
        #expect(Progress.fraction(spent: 300, of: 200) == 1)
        #expect(Progress.fraction(spent: -10, of: 200) == 0)
        #expect(Progress.fraction(spent: 10, of: 0) == 1)
        #expect(Progress.fraction(spent: 0, of: 0) == 0)
    }
}
