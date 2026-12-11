import Foundation

/// A spending category: Plaid's `personal_finance_category.primary` value (BR-8).
/// Stored by raw value, so existing constants must never change.
struct CategoryID: RawRepresentable, Hashable, Codable, Sendable {
    let rawValue: String
    init(rawValue: String) { self.rawValue = rawValue }

    static let income = CategoryID(rawValue: "INCOME")
    static let transferIn = CategoryID(rawValue: "TRANSFER_IN")
    static let transferOut = CategoryID(rawValue: "TRANSFER_OUT")
    static let loanPayments = CategoryID(rawValue: "LOAN_PAYMENTS")
    static let bankFees = CategoryID(rawValue: "BANK_FEES")
    static let entertainment = CategoryID(rawValue: "ENTERTAINMENT")
    static let foodAndDrink = CategoryID(rawValue: "FOOD_AND_DRINK")
    static let generalMerchandise = CategoryID(rawValue: "GENERAL_MERCHANDISE")
    static let homeImprovement = CategoryID(rawValue: "HOME_IMPROVEMENT")
    static let medical = CategoryID(rawValue: "MEDICAL")
    static let personalCare = CategoryID(rawValue: "PERSONAL_CARE")
    static let generalServices = CategoryID(rawValue: "GENERAL_SERVICES")
    static let governmentAndNonProfit = CategoryID(rawValue: "GOVERNMENT_AND_NON_PROFIT")
    static let transportation = CategoryID(rawValue: "TRANSPORTATION")
    static let travel = CategoryID(rawValue: "TRAVEL")
    static let rentAndUtilities = CategoryID(rawValue: "RENT_AND_UTILITIES")
    static let other = CategoryID(rawValue: "OTHER")

    /// Money moving between your own accounts, card payments and pay: never "spending" (BR-1).
    static let nonSpending: Set<CategoryID> = [.income, .transferIn, .transferOut, .loanPayments]

    /// Fast spending check without hashing into `Set<CategoryID>` in hot loops.
    var isSpending: Bool {
        switch rawValue {
        case "INCOME", "TRANSFER_IN", "TRANSFER_OUT", "LOAN_PAYMENTS": false
        default: true
        }
    }
}
