import Foundation

/// How often a recurring payment happens. Raw values match Plaid and are stored.
enum RecurringFrequency: String, Codable, Sendable {
    case weekly = "WEEKLY", biweekly = "BIWEEKLY", semiMonthly = "SEMI_MONTHLY"
    case monthly = "MONTHLY", annually = "ANNUALLY", unknown = "UNKNOWN"

    /// One payment expressed as a monthly amount. Multiplies before dividing to stay exact.
    func monthly(_ amount: Decimal) -> Decimal {
        switch self {
        case .weekly: amount * 52 / 12
        case .biweekly: amount * 26 / 12
        case .semiMonthly: amount * 2
        case .monthly, .unknown: amount
        case .annually: amount / 12
        }
    }
}

enum RecurringDirection: String, Codable, Sendable { case inflow, outflow }

/// Plaid's confidence in a stream. Raw values match Plaid and are stored.
enum RecurringStatus: String, Codable, Sendable {
    case mature = "MATURE", earlyDetection = "EARLY_DETECTION", tombstoned = "TOMBSTONED", unknown = "UNKNOWN"
}

/// BR-10. Raw values are stored.
enum RecurringKind: String, Codable, Sendable { case subscription, bill }

/// A recurring payment as the rules see it: Plaid's stream with the user's edits applied.
struct RecurringStream: Identifiable, Hashable, Sendable {
    let id: String
    var accountID: String
    var merchantName: String
    var category: CategoryID
    var detailedCategory: String?
    var frequency: RecurringFrequency
    var direction: RecurringDirection
    var status: RecurringStatus
    var lastAmount: Decimal
    var previousAmount: Decimal?
    var predictedNextDate: LocalDate?
    /// User edits.
    var kindOverride: RecurringKind?
    var isHidden: Bool
    var isTracked: Bool
    /// Merchant logo from the stream's newest transaction.
    var logoURL: URL? = nil

    var monthlyAmount: Decimal { frequency.monthly(lastAmount) }

    /// BR-9: how much more the latest payment was, when that's at least $0.50.
    var priceIncrease: Decimal? {
        guard let previousAmount else { return nil }
        let increase = lastAmount - previousAmount
        return increase >= Recurring.priceIncreaseThreshold ? increase : nil
    }

    /// BR-10: the user's choice, otherwise guessed from the category.
    var kind: RecurringKind {
        if let kindOverride { return kindOverride }
        if category == .entertainment { return .subscription }
        if let detailedCategory, Recurring.subscriptionDetailedCategories.contains(detailedCategory) { return .subscription }
        return .bill
    }

    /// Counts toward totals: an outflow Plaid is confident about (or the user tracked) and not hidden.
    var isActiveOutflow: Bool {
        direction == .outflow && !isHidden && (status == .mature || (status == .earlyDetection && isTracked))
    }
}
