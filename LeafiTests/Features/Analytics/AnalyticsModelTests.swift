import Foundation
import Testing
@testable import Leafi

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

    @Test func everydayModeExcludesFixedBillsAndRecurringStreams() {
        let stream = RecurringStream(
            id: "s-netflix", accountID: "debit", merchantName: "Netflix", category: .entertainment,
            detailedCategory: nil, frequency: .monthly, direction: .outflow, status: .mature,
            lastAmount: dec("17.49"), previousAmount: dec("15.49"),
            predictedNextDate: LocalDate(year: 2026, month: 11, day: 29),
            kindOverride: nil, isHidden: false, isTracked: true
        )
        let txns = [
            CardTransaction(id: "1", accountID: "debit", amount: dec("1850"), date: LocalDate("2026-11-01")!, merchantName: "Rent", category: .rentAndUtilities),
            CardTransaction(id: "2", accountID: "debit", amount: dec("17.49"), date: LocalDate("2026-11-02")!, merchantName: "Netflix", category: .entertainment),
            CardTransaction(id: "3", accountID: "debit", amount: dec("45"), date: LocalDate("2026-11-10")!, merchantName: "Chipotle", category: .foodAndDrink)
        ]
        let everyday = AnalyticsModel(cards: Array(SampleData.cards.prefix(2)), transactions: txns, today: today,
                                      excludeFixedRecurring: true, recurringStreams: [stream])
        #expect(everyday.spent == 45)
        #expect(everyday.pace.fixedExcludedAmount == dec("1867.49"))
        #expect(everyday.topMerchants.map(\.merchantName) == ["Chipotle"])
        #expect(everyday.insights.contains { $0.title.contains("Netflix") })
    }

    @Test func ytdScopeAndCardFilterWorkTogether() {
        let txns = [
            t("100", .foodAndDrink, card: "debit", date: "2026-03-10"),
            t("250", .travel, card: "travel", date: "2026-08-12"),
            t("50", .foodAndDrink, card: "debit", date: "2026-11-05"),
            t("999", .foodAndDrink, card: "debit", date: "2025-11-05")
        ]
        let ytdAll = AnalyticsModel(cards: Array(SampleData.cards.prefix(2)), transactions: txns, today: today, scope: .ytd(2026))
        #expect(ytdAll.spent == 400)
        let ytdDebit = AnalyticsModel(cards: Array(SampleData.cards.prefix(2)), transactions: txns, today: today,
                                      scope: .ytd(2026), selectedCardID: "debit")
        #expect(ytdDebit.spent == 150)
        // By-card still shows all cards in YTD sorted highest total first so users can switch cards.
        #expect(ytdDebit.byCard.map(\.amount) == [250, 150])
        #expect(ytdDebit.byCard.map(\.count) == [1, 2])
    }

    @Test func transactionSummaryComputesSpentIncomeAndNet() {
        let txns = [
            t("100", .foodAndDrink, date: "2026-11-02"),
            t("-20", .foodAndDrink, date: "2026-11-03"), // refund offsets spend
            t("-2500", .income, date: "2026-11-15")
        ]
        let summary = TransactionSummary.compute(txns)
        #expect(summary.count == 3)
        #expect(summary.spent == 80)
        #expect(summary.income == 2500)
        #expect(summary.net == 2420)
    }

    @Test func alertEvaluatorDetectsHikesUpcomingAndLargeCharges() {
        let streamHike = RecurringStream(
            id: "s1", accountID: "debit", merchantName: "Netflix", category: .entertainment,
            detailedCategory: nil, frequency: .monthly, direction: .outflow, status: .mature,
            lastAmount: dec("17.49"), previousAmount: dec("15.49"),
            predictedNextDate: LocalDate(year: 2026, month: 11, day: 24), // tomorrow
            kindOverride: nil, isHidden: false, isTracked: true
        )
        let txns = [
            t("20", .foodAndDrink, date: "2026-11-01"),
            t("25", .foodAndDrink, date: "2026-11-05"),
            t("30", .foodAndDrink, date: "2026-11-10"),
            t("1850", .rentAndUtilities, date: "2026-11-23"), // rent ignored for large-charge alert
            CardTransaction(id: "big", accountID: "debit", amount: dec("250"), date: today, merchantName: "Apple", category: .generalMerchandise)
        ]
        let alerts = AlertEvaluator.evaluate(transactions: txns, streams: [streamHike], today: today)
        #expect(alerts.contains { $0.title == "Bill price increase" && $0.body.contains("Netflix") })
        #expect(alerts.contains { $0.title == "Bill due tomorrow" && $0.body.contains("Netflix") })
        #expect(alerts.contains { $0.title == "Unusually large charge" && $0.body.contains("Apple") })
        #expect(!alerts.contains { $0.body.contains("1,850") })
    }
}
