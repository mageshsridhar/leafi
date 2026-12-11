import Foundation
import UserNotifications

/// An on-device local notification candidate evaluated after sync.
struct LocalAlert: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let body: String
}

/// Pure rules for on-device spending alerts (price hikes, bills due tomorrow, unusually large charges).
enum AlertEvaluator {
    static let largeChargeFloor: Decimal = 100
    static let largeChargeMultiplier: Double = 2.5

    static func evaluate(transactions: [CardTransaction], streams: [RecurringStream], today: LocalDate) -> [LocalAlert] {
        var alerts: [LocalAlert] = []
        let tomorrow = LocalDate(daysSinceEpoch: today.daysSinceEpoch + 1)

        // 1. Recurring bill price increases.
        for s in streams where s.isActiveOutflow {
            if let inc = s.priceIncrease {
                alerts.append(LocalAlert(
                    id: "alert-hike-\(s.id)-\(s.lastAmount)",
                    title: "Bill price increase",
                    body: "\(s.merchantName) went up \(MoneyFormat.amount(inc)) to \(MoneyFormat.amount(s.lastAmount))."
                ))
            }
        }

        // 2. Active recurring bills due tomorrow.
        for s in streams where s.isActiveOutflow && s.predictedNextDate == tomorrow {
            alerts.append(LocalAlert(
                id: "alert-due-\(s.id)-\(tomorrow.isoString)",
                title: "Bill due tomorrow",
                body: "\(s.merchantName) (\(MoneyFormat.amount(s.lastAmount))) is expected tomorrow."
            ))
        }

        // 3. Unusually large recent charges (last 2 days, excluding rent/utilities).
        let spendingAmounts = transactions
            .filter { $0.category.isSpending && $0.category != .rentAndUtilities && $0.amount > 0 }
            .map { NSDecimalNumber(decimal: $0.amount).doubleValue }
            .sorted()
        let median: Double = spendingAmounts.isEmpty ? 0 : spendingAmounts[spendingAmounts.count / 2]
        let threshold = max(NSDecimalNumber(decimal: largeChargeFloor).doubleValue, median * largeChargeMultiplier)
        let recentCutoff = today.daysSinceEpoch - 2

        for t in transactions where t.category.isSpending && t.category != .rentAndUtilities && t.amount > 0 {
            let days = t.effectiveDate.daysSinceEpoch
            guard days >= recentCutoff && days <= today.daysSinceEpoch else { continue }
            let amount = NSDecimalNumber(decimal: t.amount).doubleValue
            if amount >= threshold {
                alerts.append(LocalAlert(
                    id: "alert-large-\(t.id)",
                    title: "Unusually large charge",
                    body: "\(MoneyFormat.amount(t.amount)) at \(t.merchantName)."
                ))
            }
        }

        return alerts
    }
}

/// Schedules deduplicated on-device local notifications (no push server required).
@MainActor
enum LocalAlerts {
    private static let deliveredKey = "alerts.deliveredIDs"
    private static let maxStoredIDs = 200
    private static let maxPerRefresh = 3

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    static func deliverNewAlerts(transactions: [CardTransaction], streams: [RecurringStream],
                                 today: LocalDate, defaults: UserDefaults = .standard) {
        let candidates = AlertEvaluator.evaluate(transactions: transactions, streams: streams, today: today)
        guard !candidates.isEmpty else { return }

        var delivered = defaults.stringArray(forKey: deliveredKey) ?? []
        var deliveredSet = Set(delivered)
        let fresh = candidates.filter { !deliveredSet.contains($0.id) }.prefix(maxPerRefresh)
        guard !fresh.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        for alert in fresh {
            let content = UNMutableNotificationContent()
            content.title = alert.title
            content.body = alert.body
            content.sound = .default
            let request = UNNotificationRequest(identifier: alert.id, content: content, trigger: nil)
            center.add(request)
            delivered.append(alert.id)
            deliveredSet.insert(alert.id)
        }

        if delivered.count > maxStoredIDs {
            delivered = Array(delivered.suffix(maxStoredIDs))
        }
        defaults.set(delivered, forKey: deliveredKey)
    }
}
