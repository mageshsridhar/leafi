import Foundation

/// "spent" wording. When refunds outweigh spending, the month reads "back" instead of a
/// negative "spent" amount.
enum SpendText {
    static func summary(_ total: Decimal, month: String) -> (String, String) {
        (MoneyFormat.amount(total < 0 ? -total : total), total < 0 ? " back in \(month)" : " spent in \(month)")
    }

    static func cardCaption(_ total: Decimal, month: String) -> (String, String) {
        (MoneyFormat.amount(total < 0 ? -total : total), total < 0 ? "back in \(month)" : "spent in \(month)")
    }
}
