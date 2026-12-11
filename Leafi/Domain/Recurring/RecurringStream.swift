import Foundation

/// How often a recurring payment happens. Raw values match Plaid and are stored.
enum RecurringFrequency: String, Codable, Sendable {
    case weekly = "WEEKLY", biweekly = "BIWEEKLY", semiMonthly = "SEMI_MONTHLY"
    case monthly = "MONTHLY", annually = "ANNUALLY", unknown = "UNKNOWN"

    static let selectable: [RecurringFrequency] = [.weekly, .biweekly, .semiMonthly, .monthly, .annually]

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

    /// The next occurrence strictly after `date`, clamped to valid calendar days.
    func nextDate(after date: LocalDate) -> LocalDate {
        switch self {
        case .weekly:
            return LocalDate(daysSinceEpoch: date.daysSinceEpoch + 7)
        case .biweekly:
            return LocalDate(daysSinceEpoch: date.daysSinceEpoch + 14)
        case .semiMonthly:
            if date.day <= 15 {
                let day = min(date.day + 15, date.monthKey.numberOfDays)
                return LocalDate(year: date.year, month: date.month, day: day)
            } else {
                let nextMonth = date.monthKey.next
                let day = min(date.day - 15, nextMonth.numberOfDays)
                return LocalDate(year: nextMonth.year, month: nextMonth.month, day: day)
            }
        case .monthly, .unknown:
            let nextMonth = date.monthKey.next
            return LocalDate(year: nextMonth.year, month: nextMonth.month, day: min(date.day, nextMonth.numberOfDays))
        case .annually:
            let nextMonth = MonthKey(year: date.year + 1, month: date.month)
            return LocalDate(year: nextMonth.year, month: nextMonth.month, day: min(date.day, nextMonth.numberOfDays))
        }
    }

    /// The first occurrence strictly after `cutoff` when repeating from `start`.
    func firstDateAfter(_ cutoff: LocalDate, startingFrom start: LocalDate) -> LocalDate {
        var next = nextDate(after: start)
        while next <= cutoff {
            let stepped = nextDate(after: next)
            guard stepped > next else { break }
            next = stepped
        }
        return next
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

    static let manualPrefix = "manual-stream-"
    var isManual: Bool { id.hasPrefix(Self.manualPrefix) }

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
