import Foundation

enum ManualForm {
    static func lastFour(_ text: String) -> String { String(text.filter(\.isNumber).suffix(4)) }

    static func canSaveExpense(amountText: String, merchant: String, cardID: String?) -> Bool {
        NewBudgetForm.amount(from: amountText) != nil && !merchant.trimmingCharacters(in: .whitespaces).isEmpty && cardID != nil
    }

    static let categories: [CategoryID] = CategoryID.budgetable
}
