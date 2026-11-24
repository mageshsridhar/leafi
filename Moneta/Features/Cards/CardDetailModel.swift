import Foundation

/// What Card detail shows for one card (CD-1).
struct CardDetailModel {
    let cardID: String
    let transactions: [CardTransaction]
    let today: LocalDate

    private var mine: [CardTransaction] { transactions.filter { $0.accountID == cardID } }
    private var month: MonthKey { today.monthKey }
    private var spendingThisMonth: [CardTransaction] {
        mine.filter { $0.effectiveDate.monthKey == month && !CategoryID.nonSpending.contains($0.category) }
    }

    var spentThisMonth: Decimal { Spending.walletTotal(mine, in: month) }
    var changeFromLastMonth: Decimal { spentThisMonth - Spending.walletTotal(mine, in: month.previous) }
    var purchaseCount: Int { spendingThisMonth.filter { $0.amount > 0 }.count }

    struct Slice: Hashable { let category: CategoryID; let amount: Decimal }

    /// Spending by category this month, largest first, refunds netted.
    var breakdown: [Slice] {
        Dictionary(grouping: spendingThisMonth, by: \.category)
            .map { Slice(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .filter { $0.amount > 0 }
            .sorted { $0.amount > $1.amount }
    }

    var dayGroups: [DayGroup] { DayGroup.group(mine) }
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
