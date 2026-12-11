import Foundation

/// Active time scope for the Analytics tab: a single calendar month or year-to-date.
enum AnalyticsScope: Hashable, Sendable {
    case month(MonthKey)
    case ytd(Int)

    var label: String {
        switch self {
        case .month(let m): "\(m.shortName) \(m.year)"
        case .ytd(let year): "\(year) YTD"
        }
    }

    var shortLabel: String {
        switch self {
        case .month(let m): m.shortName
        case .ytd(let year): "\(year)"
        }
    }

    var previousShortLabel: String {
        switch self {
        case .month(let m): m.previous.shortName
        case .ytd(let year): "\(year - 1)"
        }
    }

    var isYTD: Bool {
        if case .ytd = self { return true }
        return false
    }
}

/// Figures, interactive chart series, and on-device insights for the Analytics tab (A-1 to A-3).
struct AnalyticsModel {
    let cards: [Card]
    let transactions: [CardTransaction]
    let today: LocalDate
    let scope: AnalyticsScope
    let selectedCardID: String?
    let excludeFixedRecurring: Bool

    /// Months available in the month stepper (oldest to newest, up to 12 months ending at `today.monthKey`).
    let availableMonths: [MonthKey]

    // A-1 Header: spending in the active scope and how it splits by category.
    let spent: Decimal
    let breakdown: [Spending.Slice]

    // Interactive spending pace curve (current period vs. previous period).
    struct PacePoint: Identifiable, Hashable, Sendable {
        let slot: Int
        let label: String
        let total: Decimal
        let doubleValue: Double
        var id: Int { slot }

        init(slot: Int, label: String, total: Decimal) {
            self.slot = slot
            self.label = label
            self.total = total
            self.doubleValue = NSDecimalNumber(decimal: total).doubleValue
        }
    }

    struct PaceComparison: Hashable, Sendable {
        let current: [PacePoint]
        let previous: [PacePoint]
        let totalSlots: Int
        let elapsedSlots: Int
        let previousAtElapsed: Decimal
        let projectedTotal: Decimal?
        /// True when the active period has recurring/fixed spend excluded or present to toggle.
        let fixedExcludedAmount: Decimal
    }
    let pace: PaceComparison

    // A-2 This week (Mon–Sun), all spending (filtered by card if selected).
    struct Week: Hashable, Sendable {
        let days: [Decimal]
        let counts: [Int]
        let todayIndex: Int
        var total: Decimal { days.reduce(0, +) }
        var average: Decimal {
            let elapsed = max(1, todayIndex + 1)
            return total / Decimal(elapsed)
        }
    }
    let thisWeek: Week

    // A-2 Top category, with its share of the active period's spending.
    struct Top: Hashable, Sendable { let category: CategoryID; let spent: Decimal; let share: Double }
    let topCategory: Top?

    // A-2 By card (for the active scope, sorted highest spend first, always showing every card so tapping switches filter).
    struct CardShare: Hashable, Sendable { let card: Card; let amount: Decimal; let count: Int }
    let byCard: [CardShare]

    // A-2 6 months (ending at `today.monthKey`, filtered by card & fixed toggle).
    struct MonthPoint: Identifiable, Hashable, Sendable {
        let month: MonthKey
        let amount: Decimal
        let doubleValue: Double
        var id: String { month.id }
        init(month: MonthKey, amount: Decimal) {
            self.month = month
            self.amount = amount
            self.doubleValue = NSDecimalNumber(decimal: amount).doubleValue
        }
    }
    let sixMonthPoints: [MonthPoint]
    let sixMonths: (months: [Decimal], average: Decimal)

    // All merchants in the active scope (sorted highest spend first) and top 5 preview.
    struct MerchantSpend: Identifiable, Hashable, Sendable {
        let merchantName: String
        let category: CategoryID
        let amount: Decimal
        let count: Int
        let logoURL: URL?
        var id: String { merchantName }
    }
    let allMerchants: [MerchantSpend]
    var topMerchants: [MerchantSpend] { Array(allMerchants.prefix(5)) }

    // On-device trend & anomaly callouts (no cloud AI).
    struct Insight: Identifiable, Hashable, Sendable {
        enum Tone: Hashable, Sendable { case positive, warning, neutral }
        enum Action: Hashable, Sendable { case category(CategoryID), recurring, none }
        let id: String
        let title: String
        let detail: String
        let tone: Tone
        let action: Action
    }
    let insights: [Insight]

    /// Transactions in the active scope matching the current filters (newest first), for fast drill-down.
    let scopedTransactions: [CardTransaction]
    private let transactionsByCategory: [CategoryID: [CardTransaction]]

    init(cards: [Card], transactions: [CardTransaction], today: LocalDate,
         scope: AnalyticsScope? = nil, selectedCardID: String? = nil,
         excludeFixedRecurring: Bool = false, recurringStreams: [RecurringStream] = []) {
        let resolvedScope = scope ?? .month(today.monthKey)
        self.cards = cards
        self.transactions = transactions
        self.today = today
        self.scope = resolvedScope
        self.selectedCardID = selectedCardID
        self.excludeFixedRecurring = excludeFixedRecurring

        // Build normalized merchant set for fixed/recurring outflow detection (1.1).
        let recurringMerchants: Set<String> = Set(
            recurringStreams
                .filter(\.isActiveOutflow)
                .map { Self.normalizeMerchant($0.merchantName) }
        )

        // Determine available months (at least 6, up to 12 if earlier history exists).
        var earliestMonth = today.monthKey
        for _ in 0..<5 { earliestMonth = earliestMonth.previous }
        var limitMonth = today.monthKey
        for _ in 0..<11 { limitMonth = limitMonth.previous }
        for t in transactions where t.category.isSpending {
            let mk = t.effectiveDate.monthKey
            if mk < earliestMonth && mk >= limitMonth { earliestMonth = mk }
        }
        self.availableMonths = MonthKey.range(from: earliestMonth, through: today.monthKey)

        // 6-month window ending at `today.monthKey`.
        var sixMonthKeys: [MonthKey] = []
        sixMonthKeys.reserveCapacity(6)
        var cursor = today.monthKey
        for _ in 0..<6 { sixMonthKeys.append(cursor); cursor = cursor.previous }
        sixMonthKeys.reverse()
        var sixMonthIndex: [MonthKey: Int] = [:]
        for (i, mk) in sixMonthKeys.enumerated() { sixMonthIndex[mk] = i }

        // 3-month baseline prior to the active month (for on-device trend callouts).
        let anchorMonth: MonthKey = switch resolvedScope {
        case .month(let m): m
        case .ytd: today.monthKey
        }
        let baselineMonths: Set<MonthKey> = [anchorMonth.previous, anchorMonth.previous.previous, anchorMonth.previous.previous.previous]

        // Week window (Mon–Sun containing `today`, or the last week of a past month).
        let weekRefDate: LocalDate = switch resolvedScope {
        case .month(let m) where m != today.monthKey:
            LocalDate(year: m.year, month: m.month, day: m.numberOfDays)
        default:
            today
        }
        let weekRefDays = weekRefDate.daysSinceEpoch
        let todayIdx = (weekRefDate.weekdaySundayZero + 6) % 7 // Monday = 0 … Sunday = 6
        let mondayDays = weekRefDays - todayIdx

        // Pace series buckets.
        let isMonthScope: Bool
        let activeMonth: MonthKey
        let prevMonth: MonthKey
        let activeYear: Int
        let prevYear: Int
        let elapsedSlots: Int
        let totalSlots: Int
        switch resolvedScope {
        case .month(let m):
            isMonthScope = true
            activeMonth = m
            prevMonth = m.previous
            activeYear = m.year
            prevYear = m.year - 1
            totalSlots = m.numberOfDays
            elapsedSlots = (m == today.monthKey) ? min(today.day, m.numberOfDays) : m.numberOfDays
        case .ytd(let y):
            isMonthScope = false
            activeMonth = today.monthKey
            prevMonth = today.monthKey.previous
            activeYear = y
            prevYear = y - 1
            totalSlots = 12
            elapsedSlots = (y == today.year) ? today.month : 12
        }

        var currentBuckets = Array(repeating: Decimal(0), count: elapsedSlots + 1)
        let prevSlotCount = isMonthScope ? prevMonth.numberOfDays : 12
        var prevBuckets = Array(repeating: Decimal(0), count: prevSlotCount + 1)

        var scopedTotal: Decimal = 0
        var fixedExcludedTotal: Decimal = 0
        var fixedInCurrentMonth: Decimal = 0
        var categoryTotals: [CategoryID: Decimal] = [:]
        var baselineCategoryTotals: [CategoryID: Decimal] = [:]
        var baselineMonthsWithData: Set<MonthKey> = []
        var cardTotals: [String: Decimal] = [:]
        var cardCounts: [String: Int] = [:]
        var weekDays = Array(repeating: Decimal(0), count: 7)
        var weekCounts = Array(repeating: 0, count: 7)
        var sixTotals = Array(repeating: Decimal(0), count: 6)

        struct MerchantAcc {
            var amount: Decimal = 0
            var count: Int = 0
            var category: CategoryID
            var logoURL: URL?
        }
        var merchantAccs: [String: MerchantAcc] = [:]
        var scopedList: [CardTransaction] = []
        var byCategoryList: [CategoryID: [CardTransaction]] = [:]

        func isFixed(_ t: CardTransaction) -> Bool {
            if t.category == .rentAndUtilities { return true }
            return !recurringMerchants.isEmpty && recurringMerchants.contains(Self.normalizeMerchant(t.merchantName))
        }

        func matchesScope(_ eff: LocalDate) -> Bool {
            switch resolvedScope {
            case .month(let m): return eff.monthKey == m
            case .ytd(let y): return eff.year == y && eff <= today
            }
        }

        for t in transactions where t.category.isSpending {
            let eff = t.effectiveDate
            let effMonth = eff.monthKey
            let fixed = isFixed(t)

            // By-card totals always include all cards in the active scope (respecting fixed toggle).
            if matchesScope(eff) && (!excludeFixedRecurring || !fixed) {
                cardTotals[t.accountID, default: 0] += t.amount
                if t.amount > 0 { cardCounts[t.accountID, default: 0] += 1 }
            }

            // Card filter applies to everything below.
            if let selectedCardID, t.accountID != selectedCardID { continue }

            // Track how much fixed/recurring spend exists in the active scope (for UI badge & smart projection).
            if matchesScope(eff) && fixed {
                fixedExcludedTotal += t.amount
                if isMonthScope && effMonth == activeMonth { fixedInCurrentMonth += t.amount }
            }

            // Respect fixed/recurring exclusion toggle.
            if excludeFixedRecurring && fixed { continue }

            // Active scope totals, categories, merchants, and drill-down transactions.
            if matchesScope(eff) {
                scopedTotal += t.amount
                categoryTotals[t.category, default: 0] += t.amount
                scopedList.append(t)
                byCategoryList[t.category, default: []].append(t)

                if var acc = merchantAccs[t.merchantName] {
                    acc.amount += t.amount
                    acc.count += 1
                    if acc.logoURL == nil { acc.logoURL = t.logoURL }
                    merchantAccs[t.merchantName] = acc
                } else {
                    merchantAccs[t.merchantName] = MerchantAcc(amount: t.amount, count: 1, category: t.category, logoURL: t.logoURL)
                }
            }

            // Baseline 3 months (for trend callouts).
            if baselineMonths.contains(effMonth) {
                baselineCategoryTotals[t.category, default: 0] += t.amount
                baselineMonthsWithData.insert(effMonth)
            }

            // Pace curves.
            if isMonthScope {
                if effMonth == activeMonth && eff.day >= 1 && eff.day <= elapsedSlots {
                    currentBuckets[eff.day] += t.amount
                } else if effMonth == prevMonth && eff.day >= 1 && eff.day <= prevSlotCount {
                    prevBuckets[eff.day] += t.amount
                }
            } else {
                if eff.year == activeYear && eff.month >= 1 && eff.month <= elapsedSlots {
                    currentBuckets[eff.month] += t.amount
                } else if eff.year == prevYear && eff.month >= 1 && eff.month <= 12 {
                    prevBuckets[eff.month] += t.amount
                }
            }

            // 6-month trend bars.
            if let idx = sixMonthIndex[effMonth] {
                sixTotals[idx] += t.amount
            }

            // This week bars.
            let dDays = eff.daysSinceEpoch
            if dDays >= mondayDays && dDays <= weekRefDays {
                let idx = dDays - mondayDays
                weekDays[idx] += t.amount
                if t.amount > 0 { weekCounts[idx] += 1 }
            }
        }

        // Sort drill-down lists newest first.
        let sortNewest: (CardTransaction, CardTransaction) -> Bool = {
            if $0.effectiveDate != $1.effectiveDate { return $0.effectiveDate > $1.effectiveDate }
            return $0.id < $1.id
        }
        scopedList.sort(by: sortNewest)
        for key in byCategoryList.keys { byCategoryList[key]?.sort(by: sortNewest) }
        self.scopedTransactions = scopedList
        self.transactionsByCategory = byCategoryList

        // Cumulative pace series.
        var curPoints: [PacePoint] = []
        curPoints.reserveCapacity(elapsedSlots)
        var running: Decimal = 0
        for s in 1...max(1, elapsedSlots) {
            running += currentBuckets[s]
            let lbl = isMonthScope ? "\(activeMonth.shortName) \(s)" : MonthKey(year: activeYear, month: s).shortName
            curPoints.append(PacePoint(slot: s, label: lbl, total: running))
        }

        var prevPoints: [PacePoint] = []
        prevPoints.reserveCapacity(prevSlotCount)
        running = 0
        for s in 1...max(1, prevSlotCount) {
            running += prevBuckets[s]
            let lbl = isMonthScope ? "\(prevMonth.shortName) \(s)" : MonthKey(year: prevYear, month: s).shortName
            prevPoints.append(PacePoint(slot: s, label: lbl, total: running))
        }
        let prevAtElapsed = prevPoints[min(elapsedSlots, prevPoints.count) - 1].total

        // Smart projection for in-progress current month: only extrapolate non-fixed daily rate,
        // then add already-paid fixed bills + remaining unpaid upcoming recurring bills in this month.
        let projected: Decimal?
        if isMonthScope && activeMonth == today.monthKey && elapsedSlots < totalSlots {
            let remainingDays = Decimal(totalSlots - elapsedSlots)
            if excludeFixedRecurring {
                let daily = scopedTotal / Decimal(max(1, elapsedSlots))
                projected = scopedTotal + daily * remainingDays
            } else {
                let everydaySoFar = max(Decimal(0), scopedTotal - fixedInCurrentMonth)
                let dailyEveryday = everydaySoFar / Decimal(max(1, elapsedSlots))
                let upcomingThisMonth = recurringStreams
                    .filter { stream in
                        guard stream.isActiveOutflow, let next = stream.predictedNextDate else { return false }
                        if let selectedCardID, stream.accountID != selectedCardID { return false }
                        return next.monthKey == activeMonth && next > today
                    }
                    .reduce(Decimal(0)) { $0 + max(0, $1.lastAmount) }
                projected = scopedTotal + dailyEveryday * remainingDays + upcomingThisMonth
            }
        } else {
            projected = nil
        }

        self.pace = PaceComparison(
            current: curPoints,
            previous: prevPoints,
            totalSlots: totalSlots,
            elapsedSlots: elapsedSlots,
            previousAtElapsed: prevAtElapsed,
            projectedTotal: projected,
            fixedExcludedAmount: fixedExcludedTotal
        )

        self.spent = scopedTotal
        let slices = categoryTotals
            .compactMap { $0.value > 0 ? Spending.Slice(category: $0.key, amount: $0.value) : nil }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.category.rawValue < $1.category.rawValue }
        self.breakdown = slices
        self.thisWeek = Week(days: weekDays, counts: weekCounts, todayIndex: todayIdx)

        let sliceTotal = slices.reduce(Decimal(0)) { $0 + $1.amount }
        self.topCategory = slices.first.map {
            Top(category: $0.category, spent: $0.amount, share: Progress.fraction(spent: $0.amount, of: sliceTotal))
        }
        self.byCard = cards
            .map { CardShare(card: $0, amount: cardTotals[$0.id] ?? 0, count: cardCounts[$0.id] ?? 0) }
            .sorted { a, b in
                if a.amount != b.amount { return a.amount > b.amount }
                return (a.card.sortOrder, a.card.name) < (b.card.sortOrder, b.card.name)
            }
        self.sixMonthPoints = zip(sixMonthKeys, sixTotals).map { MonthPoint(month: $0, amount: $1) }
        self.sixMonths = (sixTotals, sixTotals.reduce(0, +) / Decimal(sixTotals.count))

        self.allMerchants = merchantAccs
            .compactMap { name, acc -> MerchantSpend? in
                guard acc.amount > 0 else { return nil }
                return MerchantSpend(merchantName: name, category: acc.category, amount: acc.amount, count: acc.count, logoURL: acc.logoURL)
            }
            .sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.merchantName < $1.merchantName }

        // On-device trend & anomaly insights (1.3).
        var builtInsights: [Insight] = []

        // 1. Recurring bill price increase alert (already computed by RecurringStream).
        if let hike = recurringStreams
            .filter({ $0.isActiveOutflow && $0.priceIncrease != nil && (selectedCardID == nil || $0.accountID == selectedCardID) })
            .sorted(by: { ($0.priceIncrease ?? 0) > ($1.priceIncrease ?? 0) })
            .first,
           let inc = hike.priceIncrease {
            builtInsights.append(Insight(
                id: "hike-\(hike.id)",
                title: "\(hike.merchantName) went up \(MoneyFormat.amount(inc))",
                detail: "Now \(MoneyFormat.amount(hike.lastAmount)) · \(hike.frequency.label.lowercased())",
                tone: .warning,
                action: .recurring
            ))
        }

        // 2. Biggest category shift vs. 3-month baseline (scale baseline to elapsed fraction for in-progress month).
        let baseCount = baselineMonthsWithData.count
        if isMonthScope && baseCount >= 1 {
            let monthFraction = (activeMonth == today.monthKey && elapsedSlots < totalSlots)
                ? Double(elapsedSlots) / Double(totalSlots)
                : 1.0
            var bestShift: (cat: CategoryID, pct: Int, diff: Decimal)?
            for slice in slices where slice.category != .rentAndUtilities {
                guard let baseSum = baselineCategoryTotals[slice.category], baseSum > 0 else { continue }
                let avgPerMonth = NSDecimalNumber(decimal: baseSum).doubleValue / Double(baseCount)
                let expected = avgPerMonth * monthFraction
                guard expected >= 25 else { continue }
                let actual = NSDecimalNumber(decimal: slice.amount).doubleValue
                let diff = actual - expected
                let pct = Int(((diff / expected) * 100).rounded())
                if abs(pct) >= 15 && abs(diff) >= 25 {
                    if bestShift == nil || abs(diff) > abs(NSDecimalNumber(decimal: bestShift!.diff).doubleValue) {
                        bestShift = (slice.category, pct, Decimal(diff))
                    }
                }
            }
            if let shift = bestShift {
                let up = shift.pct > 0
                builtInsights.append(Insight(
                    id: "shift-\(shift.cat.rawValue)",
                    title: "\(shift.cat.displayName) \(up ? "up" : "down") \(abs(shift.pct))%",
                    detail: "vs. your \(baseCount)-month pace",
                    tone: up ? .warning : .positive,
                    action: .category(shift.cat)
                ))
            }
        }

        // 3. Fallback pace comparison insight when no bill hike or category shift triggered.
        if builtInsights.isEmpty && prevAtElapsed > 0 && scopedTotal > 0 {
            let diff = scopedTotal - prevAtElapsed
            let pct = Int((NSDecimalNumber(decimal: diff).doubleValue / NSDecimalNumber(decimal: prevAtElapsed).doubleValue * 100).rounded())
            if abs(pct) >= 5 {
                let up = diff > 0
                builtInsights.append(Insight(
                    id: "pace-\(resolvedScope.label)",
                    title: "Spending \(up ? "up" : "down") \(abs(pct))% vs. \(resolvedScope.previousShortLabel)",
                    detail: "\(up ? "↑" : "↓") \(MoneyFormat.amount(abs(diff), cents: false)) compared to the same point",
                    tone: up ? .warning : .positive,
                    action: .none
                ))
            }
        }

        self.insights = Array(builtInsights.prefix(2))
    }

    func transactions(for category: CategoryID) -> [CardTransaction] {
        transactionsByCategory[category] ?? []
    }

    func transactions(forMerchant merchant: String) -> [CardTransaction] {
        scopedTransactions.filter { $0.merchantName == merchant }
    }

    private static func normalizeMerchant(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
