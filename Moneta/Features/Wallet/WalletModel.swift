import Foundation

enum WalletFilter: Hashable, Identifiable {
    case all, recurring, category(CategoryID)
    var id: String {
        switch self {
        case .all: "all"
        case .recurring: "recurring"
        case .category(let c): c.rawValue
        }
    }
    var title: String {
        switch self {
        case .all: "All"
        case .recurring: "↻ Recurring"
        case .category(let c): c.displayName
        }
    }
}

/// Everything the Wallet screen shows, computed from stored data (W-1 to W-7).
struct WalletModel {
    let cards: [Card]
    let transactions: [CardTransaction]
    let plans: [BudgetPlan]
    let today: LocalDate
    var filter: WalletFilter = .all
    var search: String = ""

    private var month: MonthKey { today.monthKey }
    private var thisMonth: [CardTransaction] { transactions.filter { $0.effectiveDate.monthKey == month } }

    // MARK: Header (W-1)

    var walletTotal: Decimal { Spending.walletTotal(transactions, in: month) }

    var budgetTotals: BudgetTotals {
        BudgetBook(plans: plans, transactions: transactions, excludedAccounts: Set(cards.filter { !$0.countsTowardBudgets }.map(\.id)), today: today)
            .totals(in: month)
    }
    var budgetsLeft: Decimal { budgetTotals.left }
    /// Nil without budgets: the glow is then a fixed blue tint.
    var health: BudgetHealth? { plans.isEmpty ? nil : budgetTotals.health }

    /// A category's share of this month's spending, for the summary tile.
    struct Share: Hashable {
        let category: CategoryID
        let percent: Int
    }

    /// This month's spending by category, largest first: the summary tile's bar.
    var breakdown: [Spending.Slice] { Spending.byCategory(transactions, in: month) }

    /// The three largest categories with whole-number percents: the summary tile's legend.
    var topShares: [Share] {
        let total = breakdown.reduce(Decimal(0)) { $0 + $1.amount }
        guard total > 0 else { return [] }
        return breakdown.prefix(3).map { slice in
            let percent = NSDecimalNumber(decimal: slice.amount / total * 100).doubleValue.rounded()
            return Share(category: slice.category, percent: Int(percent))
        }
    }

    // MARK: Cards (W-2, V-15)

    func spent(on cardID: String) -> Decimal {
        Spending.walletTotal(transactions.filter { $0.accountID == cardID }, in: month)
    }

    static let baseOffset: CGFloat = 52
    /// Strips stay 52 pt apart up to 4 cards; beyond that they tighten so the stack is never
    /// taller than 5 strips plus one full card.
    /// `base` grows with the text size so each strip still shows its name (V-2).
    static func stackOffset(cardCount: Int, base: CGFloat = baseOffset) -> CGFloat {
        cardCount <= 4 ? base : base * 5 / CGFloat(cardCount - 1)
    }
    static func stackHeight(cardCount: Int, base: CGFloat = baseOffset, cardHeight: CGFloat) -> CGFloat {
        cardCount == 0 ? 0 : stackOffset(cardCount: cardCount, base: base) * CGFloat(cardCount - 1) + cardHeight
    }

    // MARK: Filters and list (W-4, W-5, W-7)

    var filters: [WalletFilter] {
        let byCategory = Dictionary(grouping: thisMonth.filter { $0.amount > 0 && !CategoryID.nonSpending.contains($0.category) }, by: \.category)
            .mapValues { $0.reduce(Decimal(0)) { $0 + $1.amount } }
            .sorted { $0.value > $1.value }
            .map { WalletFilter.category($0.key) }
        return [.all, .recurring] + byCategory
    }

    var dayGroups: [DayGroup] {
        var list = transactions
        if case .category(let c) = filter { list = list.filter { $0.category == c } }
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !query.isEmpty {
            list = list.filter { t in
                t.merchantName.lowercased().contains(query)
                    || (t.note?.lowercased().contains(query) ?? false)
                    || MoneyFormat.amount(t.amount < 0 ? -t.amount : t.amount).contains(query)
            }
        }
        return DayGroup.group(list)
    }

    func card(for transaction: CardTransaction) -> Card? { cards.first { $0.id == transaction.accountID } }
}

/// Running wallet spending by day, for the summary tile's graph.
struct SpendingCurve {
    struct Point: Hashable { let day: Int; let total: Decimal }
    /// Day 1 through today.
    let thisMonth: [Point]
    /// Every day of last month, for comparison.
    let lastMonth: [Point]
    let daysInMonth: Int
}

extension WalletModel {
    var spendingCurve: SpendingCurve {
        let month = today.monthKey
        func points(in m: MonthKey, through lastDay: Int) -> [SpendingCurve.Point] {
            let inMonth = transactions.filter { $0.effectiveDate.monthKey == m && !CategoryID.nonSpending.contains($0.category) }
            var byDay: [Int: Decimal] = [:]
            for t in inMonth { byDay[t.effectiveDate.day, default: 0] += t.amount }
            var running: Decimal = 0
            return (1...lastDay).map { day in running += byDay[day] ?? 0; return .init(day: day, total: running) }
        }
        return SpendingCurve(thisMonth: points(in: month, through: today.day),
                             lastMonth: points(in: month.previous, through: month.previous.numberOfDays),
                             daysInMonth: month.numberOfDays)
    }
}
