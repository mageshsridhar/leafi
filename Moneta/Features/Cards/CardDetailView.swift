import SwiftUI

/// One card: this month's spending, category split and its transactions (CD-1, CD-2).
struct CardDetailView: View {
    @Environment(AppModel.self) private var app
    let cardID: String
    @State private var showingColor = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = app.revision
        if let card = (try? app.ledger.cards())?.first(where: { $0.id == cardID }) {
            let today = LocalDate(.now, calendar: .current)
            let model = CardDetailModel(cardID: cardID, transactions: (try? app.ledger.transactions()) ?? [], today: today)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    CardFace(card: card, bankLogo: bankItem(card)?.logoPNG, spent: model.spentThisMonth, monthName: today.monthKey.shortName)
                    summary(model, month: today.monthKey).padding(.top, 12)
                    ForEach(model.dayGroups) { group in
                        SectionHeader(title: DayGroup.label(for: group.day, today: today), trailing: MoneyFormat.transaction(group.net))
                        RowGroup {
                            ForEach(group.transactions) { t in
                                NavigationLink(value: t) { TransactionRow(transaction: t, card: nil) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(Theme.gutter)
            }
            .background(Theme.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if card.needsAttention {
                    Button("Reconnect") { Task { await reconnect(card) } }.tint(.orange)
                }
                Button { showingColor = true } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Card options")
            }
            .sheet(isPresented: $showingColor) {
                CardColorSheet(card: card, bankColor: bankItem(card)?.primaryColorHex, onRemoved: { dismiss() }).presentationDetents([.medium, .large])
            }
        } else {
            ContentUnavailableView("Card not found", systemImage: "creditcard")
        }
    }

    /// PL-7: re-login through update mode, then sync.
    private func reconnect(_ card: Card) async {
        guard let plaid = await app.plaidClient() else { return }
        let service = LinkService(context: app.context, plaid: plaid, secrets: app.secrets, settings: app.settings, web: WebAuthenticator())
        try? await service.reconnect(itemID: card.itemID)
        await app.refresh()
    }

    private func bankItem(_ card: Card) -> PlaidItemRecord? {
        let id = card.itemID
        return try? app.context.fetch(.init(predicate: #Predicate<PlaidItemRecord> { $0.itemID == id })).first
    }

    private func summary(_ m: CardDetailModel, month: MonthKey) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Spent in \(month.name)").font(.caption.weight(.medium)).foregroundStyle(Theme.secondaryText)
                    Text(MoneyFormat.amount(m.spentThisMonth)).font(.title.bold()).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    let change = m.changeFromLastMonth
                    Text("\(change <= 0 ? "↓" : "↑") \(MoneyFormat.amount(change < 0 ? -change : change, cents: false)) vs \(month.previous.name)")
                        .foregroundStyle(change <= 0 ? Theme.positive : Theme.negative)
                    Text("\(m.purchaseCount) purchases").foregroundStyle(Theme.secondaryText)
                }
                .font(.caption)
            }
            if !m.breakdown.isEmpty {
                SegmentedBar(segments: m.breakdown.map { .init(color: Theme.color(for: $0.category), weight: NSDecimalNumber(decimal: $0.amount).doubleValue) })
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                    ForEach(m.breakdown.prefix(4), id: \.self) { slice in
                        HStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 2).fill(Theme.color(for: slice.category)).frame(width: 8, height: 8)
                            Text(slice.category.displayName).lineLimit(1)
                            Spacer()
                            Text(MoneyFormat.amount(slice.amount, cents: false)).foregroundStyle(Theme.secondaryText).monospacedDigit()
                        }
                        .font(.caption)
                    }
                }
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}
