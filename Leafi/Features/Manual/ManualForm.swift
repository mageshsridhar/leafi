import Foundation

enum ManualForm {
    static func lastFour(_ text: String) -> String { String(text.filter(\.isNumber).suffix(4)) }

    static func canSaveExpense(amountText: String, merchant: String, cardID: String?) -> Bool {
        NewBudgetForm.amount(from: amountText) != nil && !merchant.trimmingCharacters(in: .whitespaces).isEmpty && cardID != nil
    }

    static let categories: [CategoryID] = CategoryID.budgetable

    static func formattedDate(_ date: LocalDate, relativeTo today: LocalDate) -> String {
        if date.year == today.year {
            return "\(date.monthKey.shortName) \(date.day)"
        }
        return "\(date.monthKey.shortName) \(date.day), \(date.year)"
    }
}
