import SwiftUI

/// Drill-down route from Analytics (category slice or top merchant).
struct AnalyticsDrillRoute: Hashable {
    enum Kind: Hashable {
        case category(CategoryID)
        case merchant(String)
    }
    let kind: Kind
    let scope: AnalyticsScope
    let selectedCardID: String?
    let excludeFixedRecurring: Bool

    var title: String {
        switch kind {
        case .category(let c): c.displayName
        case .merchant(let name): name
        }
    }
}

/// Filtered transaction list pushed when tapping a category or merchant in Analytics.
struct AnalyticsTransactionsView: View {
    @Environment(AppModel.self) private var app
    let route: AnalyticsDrillRoute

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let model = app.analyticsModel(today: today, scope: route.scope,
                                       selectedCardID: route.selectedCardID,
                                       excludeFixedRecurring: route.excludeFixedRecurring)
        let cardsByID = Dictionary(uniqueKeysWithValues: model.cards.map { ($0.id, $0) })
        let transactions: [CardTransaction] = switch route.kind {
        case .category(let c): model.transactions(for: c)
        case .merchant(let name): model.transactions(forMerchant: name)
        }
        let total = transactions.reduce(Decimal(0)) { $0 + $1.amount }
        let groups = DayGroup.group(transactions)

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(route.scope.label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                    Text(MoneyFormat.amount(total < 0 ? -total : total))
                        .font(.title.bold())
                        .monospacedDigit()
                    Text("\(transactions.count) \(transactions.count == 1 ? "transaction" : "transactions")")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))

                if groups.isEmpty {
                    Text("No transactions match.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                } else {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(groups) { group in
                            SectionHeader(title: DayGroup.label(for: group.day, today: today),
                                          trailing: MoneyFormat.transaction(group.net))
                            RowGroup {
                                ForEach(group.transactions) { t in
                                    NavigationLink(value: t) {
                                        TransactionRow(transaction: t, card: cardsByID[t.accountID])
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
        }
        .background(Theme.background)
        .navigationTitle(route.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Route for viewing every merchant in the active Analytics scope.
struct AllMerchantsRoute: Hashable {
    let scope: AnalyticsScope
    let selectedCardID: String?
    let excludeFixedRecurring: Bool
}

/// Full ranked list of merchants for the selected Analytics scope, sortable by amount or visits
/// and tappable to drill into each merchant's transactions.
struct AllMerchantsView: View {
    @Environment(AppModel.self) private var app
    let route: AllMerchantsRoute

    enum Sort: String, CaseIterable { case amount = "Amount", visits = "Visits" }
    @State private var sort: Sort = .amount
    @State private var query = ""

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let accessible = app.settings.accessibleCharts
        let model = app.analyticsModel(today: today, scope: route.scope,
                                       selectedCardID: route.selectedCardID,
                                       excludeFixedRecurring: route.excludeFixedRecurring)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = model.allMerchants.filter { trimmed.isEmpty || $0.merchantName.lowercased().contains(trimmed) }
        let sorted: [AnalyticsModel.MerchantSpend] = switch sort {
        case .amount:
            filtered
        case .visits:
            filtered.sorted { $0.count != $1.count ? $0.count > $1.count : $0.amount > $1.amount }
        }
        let peakAmount = max(filtered.map { NSDecimalNumber(decimal: $0.amount).doubleValue }.max() ?? 1, 1)
        let peakVisits = max(filtered.map(\.count).max() ?? 1, 1)
        let total = filtered.reduce(Decimal(0)) { $0 + $1.amount }

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(route.scope.label)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.secondaryText)
                            Text(MoneyFormat.amount(total < 0 ? -total : total))
                                .font(.title.bold())
                                .monospacedDigit()
                            Text("\(filtered.count) \(filtered.count == 1 ? "merchant" : "merchants")")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        Spacer()
                        Picker("Sort", selection: $sort.animation(.snappy)) {
                            ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 148)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))

                if sorted.isEmpty {
                    Text(trimmed.isEmpty ? "No merchants in \(route.scope.label)." : "No merchants match “\(query)”.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(sorted) { merchant in
                            let color = Theme.chartColor(for: merchant.category, accessible: accessible)
                            let fraction: Double = switch sort {
                            case .amount:
                                min(1, max(0.04, NSDecimalNumber(decimal: merchant.amount).doubleValue / peakAmount))
                            case .visits:
                                min(1, max(0.04, Double(merchant.count) / Double(peakVisits)))
                            }
                            NavigationLink(value: AnalyticsDrillRoute(kind: .merchant(merchant.merchantName),
                                                                      scope: route.scope,
                                                                      selectedCardID: route.selectedCardID,
                                                                      excludeFixedRecurring: route.excludeFixedRecurring)) {
                                HStack(spacing: 10) {
                                    MerchantLogo(name: merchant.merchantName, logoURL: merchant.logoURL,
                                                 category: merchant.category, size: 32)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                                            Text(merchant.merchantName)
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            Text("\(merchant.count) \(merchant.count == 1 ? "visit" : "visits")")
                                                .font(.caption2)
                                                .foregroundStyle(Theme.secondaryText)
                                            Spacer(minLength: 4)
                                            Text(MoneyFormat.amount(merchant.amount, cents: merchant.amount < 100))
                                                .font(.footnote.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .monospacedDigit()
                                            Image(systemName: "chevron.right")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(Theme.secondaryText.opacity(0.6))
                                        }
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(Theme.track)
                                                Capsule().fill(color).frame(width: geo.size.width * fraction)
                                            }
                                        }
                                        .frame(height: 5)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 12)
        }
        .background(Theme.background)
        .navigationTitle("Merchants")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: Text("Search merchants"))
    }
}
