import Foundation

/// What Card detail shows for one card (CD-1).
struct CardDetailModel {
    let cardID: String
    let transactions: [CardTransaction]
    let today: LocalDate

    let spentThisMonth: Decimal
    let changeFromLastMonth: Decimal
    let purchaseCount: Int
    /// Spending by category this month, largest first, refunds netted.
    let breakdown: [Spending.Slice]
    let dayGroups: [DayGroup]

    init(cardID: String, transactions: [CardTransaction], today: LocalDate) {
        self.cardID = cardID
        self.transactions = transactions
        self.today = today

        let month = today.monthKey
        let prevMonth = month.previous
        var mine: [CardTransaction] = []
        var thisMonthTotal: Decimal = 0
        var lastMonthTotal: Decimal = 0
        var purchases = 0
        var categoryTotals: [CategoryID: Decimal] = [:]

        for t in transactions where t.accountID == cardID {
            mine.append(t)
            guard t.category.isSpending else { continue }
            let m = t.effectiveDate.monthKey
            if m == month {
                thisMonthTotal += t.amount
                if t.amount > 0 { purchases += 1 }
                categoryTotals[t.category, default: 0] += t.amount
            } else if m == prevMonth {
                lastMonthTotal += t.amount
            }
        }

        self.spentThisMonth = thisMonthTotal
        self.changeFromLastMonth = thisMonthTotal - lastMonthTotal
        self.purchaseCount = purchases
        self.breakdown = categoryTotals
            .compactMap { $0.value > 0 ? Spending.Slice(category: $0.key, amount: $0.value) : nil }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.category.rawValue < $1.category.rawValue }
        self.dayGroups = DayGroup.group(mine)
    }
}

/// CL-1: the bank's color first (when it has one), then the presets.
enum CardColorChoices {
    static func options(bankColor: String?) -> [String] {
        guard let bankColor, !CardColor.presets.contains(where: { $0.caseInsensitiveCompare(bankColor) == .orderedSame }) else {
            return CardColor.presets
        }
        return [bankColor] + CardColor.presets
    }
}
