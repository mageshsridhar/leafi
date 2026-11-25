import Foundation
import Testing
@testable import Moneta

struct AnalyticsModelTests {
    // Monday, Nov 23, 2026
    let today = LocalDate(year: 2026, month: 11, day: 23)

    func t(_ amount: String, _ category: CategoryID, card: String = "debit", date: String) -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: card, amount: dec(amount), date: LocalDate(date)!, merchantName: "M", category: category)
    }

    var model: AnalyticsModel {
        let txns = [t("100", .foodAndDrink, date: "2026-11-02"), t("50", .transportation, card: "travel", date: "2026-11-22"),
                    t("30", .foodAndDrink, date: "2026-11-23"), t("1850", .rentAndUtilities, date: "2026-11-01"),
                    t("-3000", .income, date: "2026-11-15"),
                    t("400", .foodAndDrink, date: "2026-10-10"), t("200", .foodAndDrink, date: "2026-06-10")]
        return AnalyticsModel(cards: Array(SampleData.cards.prefix(2)), transactions: txns, today: today)
    }

    @Test func bannerShowsAllSpendingThisMonth() {
        #expect(model.spent == 2030)
    }

    @Test func bannerBreakdownCoversEveryCategoryLargestFirst() {
        #expect(model.breakdown.map(\.category) == [.rentAndUtilities, .foodAndDrink, .transportation])
        #expect(model.breakdown.map(\.amount) == [1850, 130, 50])
    }

    @Test func thisWeekRunsMondayToSundayWithToday() {
        let w = model.thisWeek
        #expect(w.days.count == 7)
        #expect(w.days[0] == 30)
        #expect(w.todayIndex == 0)
        #expect(w.total == 30)
    }

    @Test func topCategoryIsTheBiggestSpendAndItsShareOfTheMonth() {
        let top = model.topCategory!
        #expect(top.category == .rentAndUtilities && top.spent == 1850)
        #expect(abs(top.share - 1850.0 / 2030) < 0.0001)
    }

    @Test func noSpendingMeansNoTopCategory() {
        #expect(AnalyticsModel(cards: [], transactions: [], today: today).topCategory == nil)
    }

    @Test func byCardUsesWalletTotals() {
        #expect(model.byCard.map(\.amount) == [1980, 50])
    }

    @Test func sixMonthsAveragesWalletTotals() {
        let six = model.sixMonths
        #expect(six.months.count == 6)
        #expect(six.months.last == 2030)
        #expect(six.average == Decimal(200 + 400 + 2030) / 6)
    }
}
