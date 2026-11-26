import Foundation
import Testing
@testable import Moneta

struct WalletSearchTests {
    let today = LocalDate(year: 2026, month: 11, day: 23)

    var model: (String) -> WalletModel {
        { query in
            WalletModel(cards: [], transactions: [
                CardTransaction(id: "shell", accountID: "a", amount: dec("48.10"), date: today, merchantName: "Shell", category: .transportation),
                CardTransaction(id: "tj", accountID: "a", amount: dec("64.21"), date: today, merchantName: "Trader Joe's", category: .foodAndDrink, note: "Party snacks"),
            ], plans: [], today: today, search: query)
        }
    }

    @Test func amountsMatchWithOrWithoutDollarSign() {
        #expect(model("$48").dayGroups.flatMap(\.transactions).map(\.id) == ["shell"])
        #expect(model("48.1").dayGroups.flatMap(\.transactions).map(\.id) == ["shell"])
    }

    @Test func matchesIgnoreCaseAndSurroundingSpaces() {
        #expect(model("  PARTY ").dayGroups.flatMap(\.transactions).map(\.id) == ["tj"])
    }
}
