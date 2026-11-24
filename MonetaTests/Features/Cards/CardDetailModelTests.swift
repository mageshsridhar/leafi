import Foundation
import Testing
@testable import Moneta

struct CardDetailModelTests {
    let today = LocalDate(year: 2026, month: 11, day: 23)

    func t(_ amount: String, _ category: CategoryID, card: String = "rewards", date: String = "2026-11-10") -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: card, amount: dec(amount), date: LocalDate(date)!, merchantName: "M", category: category)
    }

    var model: CardDetailModel {
        CardDetailModel(cardID: "rewards", transactions: [
            t("100", .foodAndDrink), t("50", .foodAndDrink), t("60", .generalMerchandise), t("-10", .generalMerchandise),
            t("40", .entertainment, card: "other"), t("230", .foodAndDrink, date: "2026-10-12"), t("1200", .loanPayments),
        ], today: today)
    }

    @Test func spentThisMonthAndChangeFromLastMonth() {
        #expect(model.spentThisMonth == 200)
        #expect(model.changeFromLastMonth == -30)
        #expect(model.purchaseCount == 3)
    }

    @Test func breakdownIsLargestFirst() {
        #expect(model.breakdown.map(\.category) == [.foodAndDrink, .generalMerchandise])
        #expect(model.breakdown.map(\.amount) == [150, 50])
    }

    @Test func listsOnlyThisCardsTransactions() {
        #expect(model.dayGroups.flatMap(\.transactions).allSatisfy { $0.accountID == "rewards" })
    }

    @Test func colorChoicesStartWithTheBankColor() {
        #expect(CardColorChoices.options(bankColor: "#123456") == ["#123456"] + CardColor.presets)
        #expect(CardColorChoices.options(bankColor: nil) == CardColor.presets)
        #expect(CardColorChoices.options(bankColor: CardColor.presets[2]) == CardColor.presets)
    }
}
