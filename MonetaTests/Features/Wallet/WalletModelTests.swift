import Foundation
import Testing
@testable import Moneta

struct WalletModelTests {
    let today = LocalDate(year: 2026, month: 11, day: 23)
    let cards = Array(SampleData.cards.prefix(3))

    func t(_ id: String, _ amount: String, _ category: CategoryID, card: String = "debit", date: String = "2026-11-10", note: String? = nil) -> CardTransaction {
        CardTransaction(id: id, accountID: card, amount: dec(amount), date: LocalDate(date)!, merchantName: id, category: category, note: note)
    }

    var transactions: [CardTransaction] {
        [t("Whole Foods", "100", .foodAndDrink), t("Shell", "40", .transportation, card: "travel"),
         t("Target", "60", .generalMerchandise, card: "rewards"), t("Cafe", "20", .foodAndDrink, card: "rewards", note: "with Sam"),
         t("Payroll", "-2940", .income), t("Old", "500", .foodAndDrink, date: "2026-10-30")]
    }

    func model(filter: WalletFilter = .all, search: String = "") -> WalletModel {
        let plan = BudgetPlan(category: .foodAndDrink, startMonth: today.monthKey, amounts: [today.monthKey: 200], modes: [today.monthKey: .rollOverAll])
        return WalletModel(cards: cards, transactions: transactions, plans: [plan], today: today, filter: filter, search: search)
    }

    @Test func withoutBudgetsThereIsNoHealth() {
        let m = WalletModel(cards: cards, transactions: transactions, plans: [], today: today, filter: .all, search: "")
        #expect(m.health == nil)
        #expect(m.walletTotal == 220)
    }

    @Test func headerShowsWalletTotalAndBudgetLeft() {
        let m = model()
        #expect(m.walletTotal == 220)
        #expect(m.budgetsLeft == 80)
        #expect(m.health == .onTrack)
    }

    @Test func summaryTileSplitsThisMonthsSpendingByCategory() {
        let m = model()
        #expect(m.breakdown.map(\.category) == [.foodAndDrink, .generalMerchandise, .transportation])
        // 120, 60 and 40 of 220, rounded to whole percents.
        #expect(m.topShares.map(\.percent) == [55, 27, 18])
    }

    @Test func summaryTileShowsAtMostThreeCategories() {
        let extra = [t("Netflix", "15", .entertainment), t("Gym", "10", .personalCare)]
        let m = WalletModel(cards: cards, transactions: transactions + extra, plans: [], today: today, filter: .all, search: "")
        #expect(m.breakdown.count == 5)
        #expect(m.topShares.map(\.category) == [.foodAndDrink, .generalMerchandise, .transportation])
    }

    @Test func summaryTileHasNoSharesWithoutSpending() {
        let m = WalletModel(cards: cards, transactions: [], plans: [], today: today, filter: .all, search: "")
        #expect(m.topShares.isEmpty)
    }

    @Test func eachCardShowsItsSpendingThisMonth() {
        let m = model()
        #expect(m.spent(on: "debit") == 100)
        #expect(m.spent(on: "travel") == 40)
        #expect(m.spent(on: "rewards") == 80)
    }

    @Test func filtersAreAllRecurringThenCategoriesBySpending() {
        #expect(model().filters == [.all, .recurring, .category(.foodAndDrink), .category(.generalMerchandise), .category(.transportation)])
    }

    @Test func allShowsThisMonthsAndOlderTransactionsNewestFirst() {
        let groups = model().dayGroups
        #expect(groups.first?.day == LocalDate("2026-11-10"))
        #expect(groups.last?.day == LocalDate("2026-10-30"))
    }

    @Test func categoryFilterNarrowsTheList() {
        let ids = model(filter: .category(.foodAndDrink)).dayGroups.flatMap(\.transactions).map(\.id)
        #expect(Set(ids) == ["Whole Foods", "Cafe", "Old"])
    }

    @Test func searchMatchesMerchantAmountAndNote() {
        #expect(model(search: "shell").dayGroups.flatMap(\.transactions).map(\.id) == ["Shell"])
        #expect(model(search: "60").dayGroups.flatMap(\.transactions).map(\.id) == ["Target"])
        #expect(model(search: "sam").dayGroups.flatMap(\.transactions).map(\.id) == ["Cafe"])
    }

    @Test func stackOverlapTightensWithMoreCards() {
        #expect(WalletModel.stackOffset(cardCount: 3) == 52)
        #expect(WalletModel.stackOffset(cardCount: 4) == 52)
        #expect(WalletModel.stackOffset(cardCount: 8) == CGFloat(52 * 5) / 7)
        #expect(abs(WalletModel.stackHeight(cardCount: 8, cardHeight: 233) - (52 * 5 + 233)) < 0.001)
        #expect(WalletModel.stackHeight(cardCount: 0, cardHeight: 233) == 0)
    }
}
