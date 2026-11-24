import Foundation

/// A transaction as the app's rules see it: Plaid's data with the user's edits applied.
/// Plaid amounts are positive for money out and negative for money in (refunds, pay).
struct CardTransaction: Identifiable, Hashable, Sendable {
    let id: String
    var accountID: String
    var amount: Decimal
    var date: LocalDate
    var authorizedDate: LocalDate?
    var merchantName: String
    var category: CategoryID
    var isPending: Bool
    var isExcludedFromBudgets: Bool
    var note: String?
    var logoURL: URL?

    init(id: String, accountID: String, amount: Decimal, date: LocalDate, authorizedDate: LocalDate? = nil,
         merchantName: String, category: CategoryID, isPending: Bool = false,
         isExcludedFromBudgets: Bool = false, note: String? = nil, logoURL: URL? = nil) {
        self.id = id
        self.accountID = accountID
        self.amount = amount
        self.date = date
        self.authorizedDate = authorizedDate
        self.merchantName = merchantName
        self.category = category
        self.isPending = isPending
        self.isExcludedFromBudgets = isExcludedFromBudgets
        self.note = note
        self.logoURL = logoURL
    }

    /// The day that decides which month the transaction belongs to (BR-7).
    var effectiveDate: LocalDate { authorizedDate ?? date }
}
