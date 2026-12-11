import Foundation
import Testing
@testable import Leafi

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

    @Test func recurringDateSteppingClampsMonthEndAndLeapDays() {
        let jan31 = LocalDate(year: 2026, month: 1, day: 31)
        #expect(RecurringFrequency.monthly.nextDate(after: jan31) == LocalDate(year: 2026, month: 2, day: 28))
        #expect(RecurringFrequency.weekly.nextDate(after: jan31) == LocalDate(year: 2026, month: 2, day: 7))
        #expect(RecurringFrequency.biweekly.nextDate(after: jan31) == LocalDate(year: 2026, month: 2, day: 14))
        let leap = LocalDate(year: 2028, month: 2, day: 29)
        #expect(RecurringFrequency.annually.nextDate(after: leap) == LocalDate(year: 2029, month: 2, day: 28))
        let jan1 = LocalDate(year: 2026, month: 1, day: 1)
        let jan16 = RecurringFrequency.semiMonthly.nextDate(after: jan1)
        #expect(jan16 == LocalDate(year: 2026, month: 1, day: 16))
        #expect(RecurringFrequency.semiMonthly.nextDate(after: jan16) == LocalDate(year: 2026, month: 2, day: 1))
        // Backdated start advances strictly past today.
        let oct10 = LocalDate(year: 2026, month: 10, day: 10)
        let dec10 = LocalDate(year: 2026, month: 12, day: 10)
        #expect(RecurringFrequency.monthly.firstDateAfter(dec10, startingFrom: oct10) == LocalDate(year: 2027, month: 1, day: 10))
    }
}
