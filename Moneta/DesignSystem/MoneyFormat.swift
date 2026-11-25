import Foundation

/// Money as text (V-4). Uses a true minus sign "−" and fixed US formatting.
enum MoneyFormat {
    private static let minus = "\u{2212}"

    /// "$1,284.10", or "$445" without cents. Negative values read "−$18".
    static func amount(_ value: Decimal, cents: Bool = true) -> String {
        let text = digits(abs(value), cents: cents)
        return value < 0 && text != "0" && text != "0.00" ? "\(minus)$\(text)" : "$\(text)"
    }

    /// Plaid's sign convention: positive is money out, shown plainly ("$64.21", expenses are the
    /// default); negative is money in, shown with a plus ("+$2,940.00").
    static func transaction(_ plaidAmount: Decimal) -> String {
        plaidAmount >= 0 ? "$\(digits(plaidAmount, cents: true))" : "+$\(digits(abs(plaidAmount), cents: true))"
    }

    /// A change, e.g. rollover: "+$38", "−$12", "$0".
    static func signed(_ value: Decimal, cents: Bool = true) -> String {
        value == 0 ? amount(0, cents: cents) : value > 0 ? "+" + amount(value, cents: cents) : amount(value, cents: cents)
    }

    /// For big figures with small cents: ("$1,284", ".10").
    static func parts(_ value: Decimal) -> (String, String) {
        let full = amount(value)
        guard let dot = full.lastIndex(of: ".") else { return (full, "") }
        return (String(full[..<dot]), String(full[dot...]))
    }

    private static func digits(_ value: Decimal, cents: Bool) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        f.minimumFractionDigits = cents ? 2 : 0
        f.maximumFractionDigits = cents ? 2 : 0
        f.roundingMode = .halfUp
        return f.string(from: value as NSDecimalNumber) ?? "0"
    }

    private static func abs(_ v: Decimal) -> Decimal { v < 0 ? -v : v }
}
