import SwiftUI

/// Analytics tab: left-to-spend banner and widgets (A-1 to A-3).
struct AnalyticsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let cards = (try? app.ledger.cards()) ?? []
        let streams = (try? app.ledger.recurringStreams()) ?? []
        let m = AnalyticsModel(cards: cards, transactions: (try? app.ledger.transactions()) ?? [],
                               plans: (try? app.ledger.budgetPlans()) ?? [], today: today)
        let loading = app.isFirstLoad && cards.isEmpty
        NavigationStack {
            BannerScreen(health: m.totals.health, bannerHeight: 360) {
                banner(m).skeleton(loading)
            } content: {
                VStack(spacing: 10) {
                    upcoming(streams, cards: cards, today: today)
                    HStack(alignment: .top, spacing: 10) { thisWeek(m); topCategory(m) }
                    HStack(alignment: .top, spacing: 10) { byCard(m); sixMonths(m) }
                }
                .padding(.top, 22)
                .skeleton(loading)
            }
            .refreshable { await app.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: RecurringRoute.self) { _ in RecurringView() }
        }
    }

    private func banner(_ m: AnalyticsModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text("Analytics").font(.largeTitle.bold())
                Spacer()
                Sparkline(values: m.runningSpend.map { NSDecimalNumber(decimal: $0).doubleValue }).frame(width: 84, height: 32)
            }
            .padding(.top, 8)
            Text("Left to spend · \(m.today.monthKey.name)").font(.subheadline).opacity(0.85).padding(.top, 10)
            RollingAmount(value: m.totals.left, font: .system(size: 70, weight: .semibold))
            ProgressBar(fraction: Progress.fraction(spent: m.totals.spent, of: m.totals.available),
                        pace: Progress.fraction(spent: m.totals.pace, of: m.totals.available),
                        color: .white, track: .white.opacity(0.28), tick: .black.opacity(0.55), height: 8)
                .padding(.top, 10)
            if let allowance = m.dailyAllowance {
                GlassPill(text: "● \(m.totals.health.label.prefix(1).uppercased() + m.totals.health.label.dropFirst()) · \(MoneyFormat.amount(allowance, cents: false))/day for \(m.daysLeft) days")
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder private func upcoming(_ streams: [RecurringStream], cards: [Card], today: LocalDate) -> some View {
        let next = Upcoming.next(3, from: streams, today: today)
        let subs = Recurring.subscriptionTotals(streams)
        let count = streams.filter { $0.isActiveOutflow && $0.kind == .subscription }.count
        NavigationLink(value: RecurringRoute()) {
            WidgetTile(title: "Upcoming bills", dot: Theme.positive) {
                Text("\(count) subscriptions · \(MoneyFormat.amount(subs.monthly, cents: false))/mo ›").font(.caption).foregroundStyle(Theme.secondaryText)
                HStack(alignment: .top, spacing: 10) {
                    ForEach(next) { s in
                        VStack(alignment: .leading, spacing: 4) {
                            MerchantLogo(name: s.merchantName, logoURL: s.logoURL, category: s.category, size: 30, cardColorHex: cards.first { $0.id == s.accountID }?.colorHex)
                            Text(s.merchantName).font(.footnote.weight(.semibold)).lineLimit(1).padding(.top, 4)
                            Text("\(Upcoming.shortDay(s.predictedNextDate!, today: today)) · \(MoneyFormat.amount(s.lastAmount))")
                                .font(.caption2).foregroundStyle(Theme.secondaryText).monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if next.isEmpty { Text("Nothing due soon.").font(.footnote).foregroundStyle(Theme.secondaryText) }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func thisWeek(_ m: AnalyticsModel) -> some View {
        let w = m.thisWeek
        let peak = w.days.max() ?? 0
        return WidgetTile(title: "This week") {
            Text(MoneyFormat.amount(w.total, cents: false)).font(.title2.bold()).monospacedDigit()
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3).fill(i == w.todayIndex ? Theme.accent : Theme.track)
                        .frame(height: max(4, 44 * Progress.fraction(spent: w.days[i], of: peak)))
                }
            }
            .frame(height: 44, alignment: .bottom)
        }
    }

    @ViewBuilder private func topCategory(_ m: AnalyticsModel) -> some View {
        WidgetTile(title: "Top category") {
            if let top = m.topCategory {
                HStack {
                    Ring(fraction: top.share, color: Theme.color(for: top.category)).frame(width: 52, height: 52)
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(MoneyFormat.amount(top.spent, cents: false)).font(.title3.bold()).monospacedDigit()
                        Text(top.category.displayName).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                    }
                }
            } else {
                Text("No budgets yet.").font(.footnote).foregroundStyle(Theme.secondaryText)
            }
        }
    }

    private func byCard(_ m: AnalyticsModel) -> some View {
        WidgetTile(title: "By card") {
            SegmentedBar(segments: m.byCard.map { .init(color: Color(hex: $0.card.colorHex), weight: max(0, NSDecimalNumber(decimal: $0.amount).doubleValue)) }, height: 8)
            ForEach(m.byCard, id: \.self) { share in
                HStack(spacing: 6) {
                    MiniCardBadge(colorHex: share.card.colorHex, width: 16)
                    Text(share.card.name.split(separator: " ").first.map(String.init) ?? share.card.name).lineLimit(1)
                    Spacer()
                    Text(MoneyFormat.amount(share.amount, cents: false)).foregroundStyle(Theme.secondaryText).monospacedDigit()
                        .lineLimit(1).fixedSize()
                }
                .font(.caption)
            }
        }
    }

    private func sixMonths(_ m: AnalyticsModel) -> some View {
        let six = m.sixMonths
        let peak = six.months.max() ?? 0
        return WidgetTile(title: "6 months") {
            (Text(MoneyFormat.amount(six.average, cents: false)).font(.title3.bold()) + Text(" avg").font(.caption).foregroundColor(Theme.secondaryText))
                .monospacedDigit()
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(Array(six.months.enumerated()), id: \.offset) { i, v in
                    RoundedRectangle(cornerRadius: 3).fill(i == six.months.count - 1 ? Color.primary : Theme.track)
                        .frame(height: max(4, 44 * Progress.fraction(spent: v, of: peak)))
                }
            }
            .frame(height: 44, alignment: .bottom)
        }
    }
}

/// A small white line chart for banners.
struct Sparkline: View {
    let values: [Double]
    var body: some View {
        GeometryReader { geo in
            let peak = max(values.max() ?? 1, 1)
            Path { p in
                for (i, v) in values.enumerated() {
                    let x = values.count > 1 ? geo.size.width * CGFloat(i) / CGFloat(values.count - 1) : 0
                    let y = geo.size.height * (1 - CGFloat(v / peak))
                    i == 0 ? p.move(to: CGPoint(x: x, y: y)) : p.addLine(to: CGPoint(x: x, y: y))
                }
            }
            .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

/// A progress ring.
struct Ring: View {
    let fraction: Double
    let color: Color
    var body: some View {
        ZStack {
            Circle().stroke(Theme.track, lineWidth: 7)
            Circle().trim(from: 0, to: fraction).stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }
}
