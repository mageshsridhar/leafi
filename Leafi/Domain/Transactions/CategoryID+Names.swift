import Foundation

extension CategoryID {
    /// Every category Plaid documents today, in picker order.
    static let allKnown: [CategoryID] = [
        .foodAndDrink, .generalMerchandise, .transportation, .travel, .entertainment, .rentAndUtilities,
        .generalServices, .personalCare, .medical, .homeImprovement, .bankFees, .governmentAndNonProfit,
        .other, .income, .transferIn, .transferOut, .loanPayments,
    ]

    /// Categories a budget can be made for (spending only).
    static let budgetable: [CategoryID] = allKnown.filter { !nonSpending.contains($0) }

    /// BR-8: readable name. Unknown future Plaid values are title-cased.
    var displayName: String {
        Self.names[self] ?? rawValue.split(separator: "_").map { $0.capitalized }.joined(separator: " ")
    }

    private static let names: [CategoryID: String] = [
        .income: "Income", .transferIn: "Transfer In", .transferOut: "Transfer Out",
        .loanPayments: "Loan & Card Payments", .bankFees: "Bank Fees", .entertainment: "Entertainment",
        .foodAndDrink: "Food & Drink", .generalMerchandise: "Shopping", .homeImprovement: "Home",
        .medical: "Medical", .personalCare: "Personal Care", .generalServices: "Services",
        .governmentAndNonProfit: "Government & Charity", .transportation: "Transport", .travel: "Travel",
        .rentAndUtilities: "Rent & Utilities", .other: "Other",
    ]
}
