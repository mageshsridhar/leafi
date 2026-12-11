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
    var filter: WalletFilter
    var search: String

    // Precomputed single-pass metrics so multiple reads per body eval are O(1).
    let walletTotal: Decimal
    let budgetTotals: BudgetTotals
    let filters: [WalletFilter]
    private let spentByCard: [String: Decimal]
    private let cardsByID: [String: Card]

    init(cards: [Card], transactions: [CardTransaction], plans: [BudgetPlan], today: LocalDate,
         filter: WalletFilter = .all, search: String = "") {
        self.cards = cards
        self.transactions = transactions
        self.plans = plans
        self.today = today
        self.filter = filter
        self.search = search

        let month = today.monthKey
        var cardsMap: [String: Card] = [:]
        cardsMap.reserveCapacity(cards.count)
        var excludedAccounts: Set<String> = []
        for c in cards {
            cardsMap[c.id] = c
            if !c.countsTowardBudgets { excludedAccounts.insert(c.id) }
        }
        self.cardsByID = cardsMap

        var total: Decimal = 0
        var byCard: [String: Decimal] = [:]
        var positiveByCategory: [CategoryID: Decimal] = [:]

        for t in transactions where t.effectiveDate.monthKey == month && t.category.isSpending {
            total += t.amount
            byCard[t.accountID, default: 0] += t.amount
            if t.amount > 0 {
                positiveByCategory[t.category, default: 0] += t.amount
            }
        }
        self.walletTotal = total
        self.spentByCard = byCard
        self.filters = [.all, .recurring] + positiveByCategory
            .sorted { $0.value > $1.value }
            .map { WalletFilter.category($0.key) }

        if plans.isEmpty {
            self.budgetTotals = BudgetTotals(available: 0, spent: 0, carriedIn: 0, pace: 0)
        } else {
            self.budgetTotals = BudgetBook(plans: plans, transactions: transactions,
                                           excludedAccounts: excludedAccounts, today: today)
                .totals(in: month)
        }
    }

    // MARK: Header (W-1)

    var budgetsLeft: Decimal { budgetTotals.left }
    /// Nil without budgets: the glow is then a fixed blue tint.
    var health: BudgetHealth? { plans.isEmpty ? nil : budgetTotals.health }

    // MARK: Cards (W-2, V-15)

    func spent(on cardID: String) -> Decimal {
        spentByCard[cardID] ?? 0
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

    var dayGroups: [DayGroup] {
        let query = search.trimmingCharacters(in: .whitespaces)
        let checkAmount = !query.isEmpty && query.utf8.contains { ($0 >= 48 && $0 <= 57) || $0 == 36 || $0 == 46 || $0 == 44 }
        let categoryFilter: CategoryID? = if case .category(let c) = filter { c } else { nil }

        if categoryFilter == nil && query.isEmpty {
            return DayGroup.group(transactions)
        }

        var list: [CardTransaction] = []
        list.reserveCapacity(min(transactions.count, 256))
        for t in transactions {
            if let categoryFilter, t.category != categoryFilter { continue }
            if !query.isEmpty {
                let matched = t.merchantName.localizedCaseInsensitiveContains(query)
                    || (t.note?.localizedCaseInsensitiveContains(query) ?? false)
                    || (checkAmount && MoneyFormat.amount(t.amount < 0 ? -t.amount : t.amount).localizedCaseInsensitiveContains(query))
                if !matched { continue }
            }
            list.append(t)
        }
        return DayGroup.group(list)
    }

    func card(for transaction: CardTransaction) -> Card? { cardsByID[transaction.accountID] }
}

/// Running totals for a filtered or multi-selected set of transactions (Search summary).
struct TransactionSummary: Equatable, Sendable {
    let count: Int
    let spent: Decimal
    let income: Decimal
    var net: Decimal { income - spent }

    static func compute(_ transactions: [CardTransaction]) -> TransactionSummary {
        var spent: Decimal = 0
        var income: Decimal = 0
        for t in transactions {
            if t.category == .income {
                income += t.amount < 0 ? -t.amount : t.amount
            } else if t.category.isSpending {
                spent += t.amount
            }
        }
        return TransactionSummary(count: transactions.count, spent: spent, income: income)
    }
}

/// Running wallet spending by day, for the summary tile's graph.
struct SpendingCurve {
    struct Point: Hashable {
        let day: Int
        let total: Decimal
        let doubleValue: Double
        init(day: Int, total: Decimal) {
            self.day = day
            self.total = total
            self.doubleValue = NSDecimalNumber(decimal: total).doubleValue
        }
    }
    /// Day 1 through today.
    let thisMonth: [Point]
    /// Every day of last month, for comparison.
    let lastMonth: [Point]
    let daysInMonth: Int
}

extension WalletModel {
    var spendingCurve: SpendingCurve {
        let month = today.monthKey
        let prev = month.previous
        var thisByDay = Array(repeating: Decimal(0), count: today.day + 1)
        var lastByDay = Array(repeating: Decimal(0), count: prev.numberOfDays + 1)
        for t in transactions where t.category.isSpending {
            let eff = t.effectiveDate
            let m = eff.monthKey
            if m == month && eff.day >= 1 && eff.day <= today.day {
                thisByDay[eff.day] += t.amount
            } else if m == prev && eff.day >= 1 && eff.day <= prev.numberOfDays {
                lastByDay[eff.day] += t.amount
            }
        }
        var thisPoints: [SpendingCurve.Point] = []
        thisPoints.reserveCapacity(today.day)
        var running: Decimal = 0
        for day in 1...today.day {
            running += thisByDay[day]
            thisPoints.append(.init(day: day, total: running))
        }
        var lastPoints: [SpendingCurve.Point] = []
        lastPoints.reserveCapacity(prev.numberOfDays)
        running = 0
        for day in 1...prev.numberOfDays {
            running += lastByDay[day]
            lastPoints.append(.init(day: day, total: running))
        }
        return SpendingCurve(thisMonth: thisPoints, lastMonth: lastPoints, daysInMonth: month.numberOfDays)
    }
}
