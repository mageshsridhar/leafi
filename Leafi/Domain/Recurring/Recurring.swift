import Foundation

/// Totals and lists for recurring payments (R-1, R-4, R-6).
enum Recurring {
    static let priceIncreaseThreshold: Decimal = Decimal(string: "0.50")!
    static let subscriptionDetailedCategories: Set<String> = ["PERSONAL_CARE_GYMS_AND_FITNESS_CENTERS"]

    /// R-1: "About $N a month in bills & subscriptions".
    static func monthlyTotal(_ streams: [RecurringStream]) -> Decimal {
        streams.filter(\.isActiveOutflow).reduce(0) { $0 + $1.monthlyAmount }
    }

    /// R-4: subscription totals per month and per year.
    static func subscriptionTotals(_ streams: [RecurringStream]) -> (monthly: Decimal, yearly: Decimal) {
        let monthly = streams.filter { $0.isActiveOutflow && $0.kind == .subscription }.reduce(0) { $0 + $1.monthlyAmount }
        return (monthly, monthly * 12)
    }

    /// R-6: streams Plaid only suspects are recurring, not yet tracked or dismissed.
    static func possible(_ streams: [RecurringStream]) -> [RecurringStream] {
        streams.filter { $0.status == .earlyDetection && !$0.isTracked && !$0.isHidden }
    }

    /// Monthly savings from outflows the user has canceled/hidden.
    static func canceledMonthlySavings(_ streams: [RecurringStream]) -> Decimal {
        streams.filter { $0.direction == .outflow && $0.isHidden && $0.status != .tombstoned }
            .reduce(0) { $0 + $1.monthlyAmount }
    }
}
