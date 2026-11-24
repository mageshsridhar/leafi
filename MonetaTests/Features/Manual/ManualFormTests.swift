import Foundation
import Testing
@testable import Moneta

struct ManualFormTests {
    @Test func lastFourKeepsOnlyFourDigits() {
        #expect(ManualForm.lastFour("12-34 5678") == "5678")
        #expect(ManualForm.lastFour("ab") == "")
    }

    @Test func expenseFormNeedsAmountMerchantAndCard() {
        #expect(ManualForm.canSaveExpense(amountText: "12.50", merchant: "Market", cardID: "c"))
        #expect(!ManualForm.canSaveExpense(amountText: "", merchant: "Market", cardID: "c"))
        #expect(!ManualForm.canSaveExpense(amountText: "5", merchant: "  ", cardID: "c"))
        #expect(!ManualForm.canSaveExpense(amountText: "5", merchant: "Market", cardID: nil))
    }

    @Test func expenseCategoriesAreSpendingOnes() {
        #expect(ManualForm.categories.contains(.foodAndDrink))
        #expect(!ManualForm.categories.contains(.income))
    }
}
