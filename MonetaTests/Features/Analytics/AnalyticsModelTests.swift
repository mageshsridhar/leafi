import Foundation
import Testing
@testable import Moneta

struct AnalyticsModelTests {
    // Monday, Nov 23, 2026
    let today = LocalDate(year: 2026, month: 11, day: 23)
    var nov: MonthKey { today.monthKey }

    func t(_ amount: String, _ category: CategoryID, card: String = "debit", date: String) -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: card, amount: dec(amount), date: LocalDate(date)!, merchantName: "M", category: category)
    }

    var model: AnalyticsModel {
        let plans = [BudgetPlan(category: .foodAndDrink, startMonth: nov, amounts: [nov: 600], modes: [nov: .rollOverAll]),
                     BudgetPlan(category: .transportation, startMonth: nov, amounts: [nov: 300], modes: [nov: .rollOverAll])]
        let txns = [t("100", .foodAndDrink, date: "2026-11-02"), t("50", .transportation, card: "travel", date: "2026-11-22"),
                    t("30", .foodAndDrink, date: "2026-11-23"), t("1850", .rentAndUtilities, date: "2026-11-01"),
                    t("400", .foodAndDrink, date: "2026-10-10"), t("200", .foodAndDrink, date: "2026-06-10")]
        return AnalyticsModel(cards: Array(SampleData.cards.prefix(2)), transactions: txns, plans: plans, today: today)
    }

    @Test func bannerShowsLeftAndDailyAllowance() {
        #expect(model.totals.left == 720)
        #expect(model.daysLeft == 8)
        #expect(model.dailyAllowance == 90)
    }

    @Test func sparklineIsRunningBudgetedSpendingByDay() {
        let s = model.runningSpend
        #expect(s.count == 23)
        #expect(s[0] == 0 && s[1] == 100 && s[21] == 150 && s[22] == 180)
    }

    @Test func thisWeekRunsMondayToSundayWithToday() {
        let w = model.thisWeek
        #expect(w.days.count == 7)
        #expect(w.days[0] == 30)
        #expect(w.todayIndex == 0)
        #expect(w.total == 30)
    }

    @Test func topCategoryIsTheBiggestBudgetedSpend() {
        let top = model.topCategory!
        #expect(top.category == .foodAndDrink && top.spent == 130)
        #expect(abs(top.share - 130.0 / 600) < 0.0001)
    }

    @Test func byCardUsesWalletTotals() {
        #expect(model.byCard.map(\.amount) == [1980, 50])
    }

    @Test func sixMonthsAveragesWalletTotals() {
        let six = model.sixMonths
        #expect(six.months.count == 6)
        #expect(six.months.last == 2030)
        #expect(six.average == (200 + 0 + 0 + 0 + 400 + 2030) / 6)
    }
}
