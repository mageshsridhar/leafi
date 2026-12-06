#if DEBUG
import SwiftUI

/// Debug-only page showing design system pieces, for PR screenshots.
/// Launch with the `-DesignGallery` argument.
struct DesignGallery: View {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-DesignGallery") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Rows").font(.title2.bold())
                HStack { FilterPill(title: "All", isSelected: true) {}; FilterPill(title: "↻ Recurring", isSelected: false) {}; FilterPill(title: "Food & Drink", isSelected: false) {} }
                ForEach(DayGroup.group(SampleData.transactions).prefix(2)) { group in
                    SectionHeader(title: DayGroup.label(for: group.day, today: LocalDate("2026-11-23")!), trailing: MoneyFormat.transaction(group.net))
                    RowGroup {
                        ForEach(group.transactions) { t in TransactionRow(transaction: t, card: SampleData.cards.first { $0.id == t.accountID }) }
                    }
                }
                Text("Loading").font(.title2.bold())
                RowGroup {
                    ForEach(SampleData.transactions.prefix(2)) { t in TransactionRow(transaction: t, card: nil) }
                }
                .skeleton(true)
                HStack(spacing: 10) {
                    WidgetTile(title: "This week") { Text("$441").font(.title2.bold()) }
                    WidgetTile(title: "Top category", dot: Theme.color(for: .foodAndDrink)) {
                        ProgressBar(fraction: 0.77, pace: 0.77, color: Theme.color(for: .foodAndDrink))
                    }
                }
                Text("Banner").font(.title2.bold())
                ForEach([BudgetHealth.onTrack, .spendingFast, .over], id: \.self) { health in
                    ZStack(alignment: .bottomLeading) {
                        GradientBanner(health: health)
                        VStack(alignment: .leading) {
                            Text(health.rawValue).font(.caption.weight(.semibold))
                            RollingAmount(value: health == .over ? -64 : health == .spendingFast ? 182 : 445)
                        }
                        .foregroundStyle(.white).padding()
                    }
                    .frame(height: 140).clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius))
                }
                Text("Cards").font(.title2.bold())
                ForEach(SampleData.cards) { card in
                    CardFace(card: card, bankLogo: nil, spent: SampleData.spent[card.id] ?? 0, monthName: "Nov")
                }
                Text("Merchant logos with card badges").font(.title2.bold())
                HStack(spacing: 18) {
                    ForEach(SampleData.cards) { card in
                        MerchantLogo(name: card.bankName, logoURL: nil, category: .foodAndDrink, cardColorHex: card.colorHex)
                    }
                    MerchantLogo(name: "Trader Joe's", logoURL: nil, category: .foodAndDrink, size: 64, cardColorHex: SampleData.cards[0].colorHex)
                }
            }
            .padding(Theme.gutter)
        }
        .background(Theme.background)
    }
}
#endif
