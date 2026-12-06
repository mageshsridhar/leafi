import Foundation

/// Exact money values for tests. Fractional literals like `64.21` go through `Double`
/// and are not exact as `Decimal`, so tests write amounts as strings.
func dec(_ string: String) -> Decimal {
    guard let value = Decimal(string: string, locale: Locale(identifier: "en_US_POSIX")) else {
        preconditionFailure("Bad decimal literal: \(string)")
    }
    return value
}
