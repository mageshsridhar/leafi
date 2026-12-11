import SwiftUI

/// Interactive Analytics tab: month/YTD scope, card filtering, Swift Charts pace curve,
/// interactive category donut, weekly & 6-month trend bars, top merchants, upcoming bills, and card shares.
struct AnalyticsView: View {
    @Environment(AppModel.self) private var app
    @State private var scope: AnalyticsScope = .month(LocalDate(.now, calendar: .current).monthKey)
    @State private var lastMonth: MonthKey = LocalDate(.now, calendar: .current).monthKey
    @State private var selectedCardID: String? = nil
    @State private var excludeFixedRecurring = false
    @State private var selectedCategory: CategoryID? = nil
    @State private var path = NavigationPath()

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let cards = app.cachedCardsList()
        let streams = app.cachedRecurringStreams()
        let accessible = app.settings.accessibleCharts
        let m = app.analyticsModel(today: today, scope: scope, selectedCardID: selectedCardID,
                                   excludeFixedRecurring: excludeFixedRecurring)
        let cardsByID = Dictionary(uniqueKeysWithValues: cards.map { ($0.id, $0) })
        let loading = app.isFirstLoad && cards.isEmpty

        NavigationStack(path: $path) {
            BannerScreen(health: nil, bannerHeight: 240, ambient: true) {
                header(m, cards: cards, today: today).skeleton(loading)
            } content: {
                VStack(spacing: 12) {
                    if !m.insights.isEmpty {
                        insightStrip(m.insights)
                    }
                    SpendingPaceCard(model: m, excludeFixed: $excludeFixedRecurring)
                    CategoryDonutCard(model: m, accessibleColors: accessible, selectedCategory: $selectedCategory) { category in
                        path.append(AnalyticsDrillRoute(kind: .category(category), scope: scope,
                                                        selectedCardID: selectedCardID,
                                                        excludeFixedRecurring: excludeFixedRecurring))
                    }
                    WeeklySpendCard(week: m.thisWeek)
                    SixMonthTrendCard(points: m.sixMonthPoints, average: m.sixMonths.average, activeScope: scope) { tappedMonth in
                        lastMonth = tappedMonth
                        scope = .month(tappedMonth)
                        selectedCategory = nil
                    }
                    if !m.topMerchants.isEmpty {
                        topMerchants(m, accessible: accessible)
                    }
                    upcoming(streams, cardsByID: cardsByID, today: today)
                    if !m.byCard.isEmpty {
                        byCard(m)
                    }
                }
                .padding(.top, 10)
                .skeleton(loading)
            }
            .refreshable { await app.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: RecurringRoute.self) { _ in RecurringView() }
            .navigationDestination(for: AllMerchantsRoute.self) { route in AllMerchantsView(route: route) }
            .navigationDestination(for: AnalyticsDrillRoute.self) { route in AnalyticsTransactionsView(route: route) }
            .navigationDestination(for: CardTransaction.self) { t in TransactionDetailView(transactionID: t.id) }
        }
        .onChange(of: selectedCardID) { _, _ in selectedCategory = nil }
    }

    // MARK: Header & Controls

    private func header(_ m: AnalyticsModel, cards: [Card], today: LocalDate) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text("Analytics").font(.largeTitle.bold())
                Spacer()
                scopeControls(m, today: today)
            }
            .padding(.top, 8)

            if cards.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        cardFilterPill(title: "All cards", color: nil, isSelected: selectedCardID == nil) {
                            withAnimation(.snappy(duration: 0.22)) { selectedCardID = nil }
                        }
                        ForEach(cards) { card in
                            let short = card.name.split(separator: " ").first.map(String.init) ?? card.name
                            cardFilterPill(title: short, color: Color(hex: card.colorHex), isSelected: selectedCardID == card.id) {
                                withAnimation(.snappy(duration: 0.22)) {
                                    selectedCardID = (selectedCardID == card.id) ? nil : card.id
                                }
                            }
                        }
                    }
                }
                .scrollClipDisabled()
                .sensoryFeedback(.selection, trigger: selectedCardID)
            }
        }
    }

    private func scopeControls(_ m: AnalyticsModel, today: LocalDate) -> some View {
        HStack(spacing: 6) {
            if case .month(let currentMonth) = scope {
                let months = m.availableMonths
                let idx = months.firstIndex(of: currentMonth) ?? max(months.count - 1, 0)
                HStack(spacing: 2) {
                    Button {
                        guard idx > 0 else { return }
                        withAnimation(.snappy(duration: 0.22)) {
                            lastMonth = months[idx - 1]
                            scope = .month(lastMonth)
                            selectedCategory = nil
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.caption.weight(.bold))
                            .frame(width: 26, height: 28)
                    }
                    .disabled(idx <= 0)
                    .accessibilityLabel("Previous month")

                    Text(currentMonth.year == today.year ? currentMonth.shortName : "\(currentMonth.shortName) '\(String(currentMonth.year).suffix(2))")
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .frame(minWidth: 38)

                    Button {
                        guard idx < months.count - 1 else { return }
                        withAnimation(.snappy(duration: 0.22)) {
                            lastMonth = months[idx + 1]
                            scope = .month(lastMonth)
                            selectedCategory = nil
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .frame(width: 26, height: 28)
                    }
                    .disabled(idx >= months.count - 1)
                    .accessibilityLabel("Next month")
                }
                .padding(.horizontal, 4)
                .background(Theme.surface, in: Capsule())
                .tint(.primary)
            }

            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    if scope.isYTD {
                        scope = .month(lastMonth)
                    } else {
                        scope = .ytd(today.year)
                    }
                    selectedCategory = nil
                }
            } label: {
                Text(scope.isYTD ? "\(today.year) YTD" : "YTD")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 10)
                    .frame(height: 28)
                    .foregroundStyle(scope.isYTD ? Theme.surface : Color.primary)
                    .background(scope.isYTD ? Color.primary : Theme.surface, in: Capsule())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: scope)
        }
    }

    private func cardFilterPill(title: String, color: Color?, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let color {
                    Circle().fill(color).frame(width: 7, height: 7)
                }
                Text(title).font(.caption.weight(.semibold)).lineLimit(1)
            }
            .padding(.horizontal, 11)
            .frame(height: 30)
            .foregroundStyle(isSelected ? Theme.surface : Color.primary)
            .background(isSelected ? Color.primary : Theme.surface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: On-device Insights

    private func insightStrip(_ insights: [AnalyticsModel.Insight]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(insights) { insight in
                    Button {
                        switch insight.action {
                        case .category(let cat):
                            withAnimation(.snappy(duration: 0.22)) { selectedCategory = cat }
                        case .recurring:
                            path.append(RecurringRoute())
                        case .none:
                            break
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: icon(for: insight.tone))
                                .font(.caption.weight(.bold))
                                .foregroundStyle(color(for: insight.tone))
                                .frame(width: 24, height: 24)
                                .background(color(for: insight.tone).opacity(0.14), in: Circle())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(insight.title)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(insight.detail)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                            if case .recurring = insight.action {
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(Theme.secondaryText.opacity(0.65))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollClipDisabled()
    }

    private func icon(for tone: AnalyticsModel.Insight.Tone) -> String {
        switch tone {
        case .positive: "arrow.down.right"
        case .warning: "exclamationmark.triangle.fill"
        case .neutral: "chart.line.uptrend.xyaxis"
        }
    }

    private func color(for tone: AnalyticsModel.Insight.Tone) -> Color {
        switch tone {
        case .positive: Theme.positive
        case .warning: Theme.negative
        case .neutral: Theme.accent
        }
    }

    // MARK: Top Merchants

    private func topMerchants(_ m: AnalyticsModel, accessible: Bool) -> some View {
        let peak = max(m.topMerchants.first.map { NSDecimalNumber(decimal: $0.amount).doubleValue } ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Top merchants")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                NavigationLink(value: AllMerchantsRoute(scope: scope, selectedCardID: selectedCardID,
                                                        excludeFixedRecurring: excludeFixedRecurring)) {
                    HStack(spacing: 3) {
                        Text("See all (\(m.allMerchants.count))")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 10) {
                ForEach(m.topMerchants) { merchant in
                    let color = Theme.chartColor(for: merchant.category, accessible: accessible)
                    let fraction = min(1, max(0.04, NSDecimalNumber(decimal: merchant.amount).doubleValue / peak))
                    Button {
                        path.append(AnalyticsDrillRoute(kind: .merchant(merchant.merchantName), scope: scope,
                                                        selectedCardID: selectedCardID,
                                                        excludeFixedRecurring: excludeFixedRecurring))
                    } label: {
                        HStack(spacing: 10) {
                            MerchantLogo(name: merchant.merchantName, logoURL: merchant.logoURL,
                                         category: merchant.category, size: 30)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Text(merchant.merchantName)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(merchant.count) \(merchant.count == 1 ? "visit" : "visits")")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.secondaryText)
                                    Spacer()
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
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }

    // MARK: Upcoming Bills

    @ViewBuilder private func upcoming(_ streams: [RecurringStream], cardsByID: [String: Card], today: LocalDate) -> some View {
        let scopedStreams = selectedCardID.map { id in streams.filter { $0.accountID == id } } ?? streams
        let next = Upcoming.next(3, from: scopedStreams, today: today)
        let subs = Recurring.subscriptionTotals(scopedStreams)
        let count = scopedStreams.filter { $0.isActiveOutflow && $0.kind == .subscription }.count

        NavigationLink(value: RecurringRoute()) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Circle().fill(Theme.positive).frame(width: 7, height: 7)
                    Text("Upcoming bills")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                    Spacer()
                    Text("\(count) \(count == 1 ? "sub" : "subs") · \(MoneyFormat.amount(subs.monthly, cents: false))/mo")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText.opacity(0.6))
                }

                if next.isEmpty {
                    Text("Nothing due soon.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .padding(.vertical, 6)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(next.enumerated()), id: \.element.id) { index, s in
                            let due = s.predictedNextDate!
                            let parts = Upcoming.dayParts(due)
                            let daysAway = due.daysSinceEpoch - today.daysSinceEpoch
                            HStack(spacing: 10) {
                                VStack(spacing: 0) {
                                    Text(parts.0)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(index == 0 ? Theme.accent : Theme.secondaryText)
                                    Text(parts.1)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                        .monospacedDigit()
                                }
                                .frame(width: 36, height: 36)
                                .background(Theme.background.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))

                                MerchantLogo(name: s.merchantName, logoURL: s.logoURL, category: s.category,
                                             size: 32, cardColorHex: cardsByID[s.accountID]?.colorHex)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.merchantName)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    if let hike = s.priceIncrease {
                                        Text("↑ \(MoneyFormat.amount(hike)) more")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(Theme.negative)
                                            .monospacedDigit()
                                    } else {
                                        Text(s.frequency.label)
                                            .font(.caption2)
                                            .foregroundStyle(Theme.secondaryText)
                                    }
                                }

                                Spacer(minLength: 6)

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(MoneyFormat.amount(s.lastAmount))
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .monospacedDigit()
                                    Text(relativeDueLabel(daysAway: daysAway))
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(daysAway <= 1 ? Theme.accent : Theme.secondaryText)
                                        .monospacedDigit()
                                }
                            }
                            .padding(.vertical, 7)

                            if index < next.count - 1 {
                                Divider().overlay(Theme.separator)
                            }
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
        }
        .buttonStyle(.plain)
    }

    private func relativeDueLabel(daysAway: Int) -> String {
        switch daysAway {
        case ...0: "Today"
        case 1: "Tomorrow"
        default: "in \(daysAway)d"
        }
    }

    // MARK: By Card

    private func byCard(_ m: AnalyticsModel) -> some View {
        let total = m.byCard.reduce(Decimal(0)) { $0 + max(0, $1.amount) }
        let totalDouble = max(NSDecimalNumber(decimal: total).doubleValue, 0.0001)
        let peakDouble = max(m.byCard.first.map { max(0, NSDecimalNumber(decimal: $0.amount).doubleValue) } ?? 1, 1)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("By card")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText)
                Spacer()
                if total > 0 {
                    Text(MoneyFormat.amount(total, cents: false))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                        .monospacedDigit()
                }
            }

            VStack(spacing: 6) {
                ForEach(m.byCard, id: \.card.id) { share in
                    let amountDouble = max(0, NSDecimalNumber(decimal: share.amount).doubleValue)
                    let pct = total > 0 ? Int((amountDouble / totalDouble * 100).rounded()) : 0
                    let barFraction = amountDouble > 0 ? max(0.04, min(1, amountDouble / peakDouble)) : 0
                    let subtitle: String = {
                        let tag = share.card.mask.map { "•• \($0)" } ?? (share.card.isManual ? "Manual" : share.card.bankName)
                        let purchases = "\(share.count) \(share.count == 1 ? "purchase" : "purchases")"
                        return tag.isEmpty ? purchases : "\(tag) · \(purchases)"
                    }()

                    HStack(spacing: 10) {
                        MiniCardBadge(colorHex: share.card.colorHex, width: 34)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(share.card.name)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text(MoneyFormat.amount(share.amount, cents: false))
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .monospacedDigit()
                            }
                            HStack(spacing: 8) {
                                Text(subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.secondaryText)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if total > 0 {
                                    Text("\(pct)%")
                                        .font(.caption2.weight(.medium))
                                        .foregroundStyle(Theme.secondaryText)
                                        .monospacedDigit()
                                }
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Theme.track)
                                    if barFraction > 0 {
                                        Capsule()
                                            .fill(Color(hex: share.card.colorHex))
                                            .frame(width: geo.size.width * barFraction)
                                    }
                                }
                            }
                            .frame(height: 4)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Theme.background.opacity(0.55), in: RoundedRectangle(cornerRadius: 13))
                    .opacity(share.amount <= 0 ? 0.5 : 1)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}
