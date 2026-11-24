import Foundation
import Testing
@testable import Moneta

struct SpendTextTests {
    @Test func normalMonthsSaySpent() {
        #expect(SpendText.summary(dec("2981.66"), month: "November") == ("$2,981.66", " spent in November"))
        #expect(SpendText.cardCaption(dec("12"), month: "Nov") == ("$12.00", "spent in Nov"))
    }

    @Test func monthsWithMoreRefundsThanSpendingSayBack() {
        #expect(SpendText.summary(dec("-382.54"), month: "November") == ("$382.54", " back in November"))
        #expect(SpendText.cardCaption(dec("-382.54"), month: "Nov") == ("$382.54", "back in Nov"))
    }

    @Test func stripSpacingGrowsWithTextSize() {
        #expect(WalletModel.stackOffset(cardCount: 3, base: 70) == 70)
        #expect(WalletModel.stackOffset(cardCount: 8, base: 70) == CGFloat(70 * 5) / 7)
    }
}
