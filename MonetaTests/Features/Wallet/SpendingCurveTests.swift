import Foundation
import Testing
@testable import Moneta

struct SpendingCurveTests {
    let today = LocalDate(year: 2026, month: 11, day: 5)

    func t(_ amount: String, _ date: String, _ category: CategoryID = .foodAndDrink) -> CardTransaction {
        CardTransaction(id: UUID().uuidString, accountID: "a", amount: dec(amount), date: LocalDate(date)!, merchantName: "M", category: category)
    }

    var model: WalletModel {
        WalletModel(cards: [], transactions: [
            t("10", "2026-11-01"), t("5", "2026-11-03"), t("-2", "2026-11-03"), t("1000", "2026-11-04", .transferOut),
            t("20", "2026-10-02"), t("30", "2026-10-30"),
        ], plans: [], today: today)
    }

    @Test func thisMonthRunsThroughTodayAndMatchesTheWalletTotal() {
        let curve = model.spendingCurve
        #expect(curve.thisMonth.count == 5)
        #expect(curve.thisMonth.map(\.total) == [10, 10, 13, 13, 13])
        #expect(curve.thisMonth.last?.total == model.walletTotal)
    }

    @Test func lastMonthCoversTheWholeMonth() {
        let last = model.spendingCurve.lastMonth
        #expect(last.count == 31)
        #expect(last[0].total == 0 && last[1].total == 20 && last.last?.total == 50)
    }

    @Test func daysInThisMonthForTheAxis() {
        #expect(model.spendingCurve.daysInMonth == 30)
    }
}
