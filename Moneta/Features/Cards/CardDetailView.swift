import SwiftUI

/// One card: this month's spending, category split and its transactions (CD-1, CD-2).
struct CardDetailView: View {
    /// Presented as a layer over the Wallet. The Wallet flies a copy of the card in and out;
    /// this page only says where its card sits and shows it once the copy has landed.
    struct Hero {
        /// False while the Wallet's copy is flying, so only one card is ever drawn.
        let cardShown: Bool
        /// The card's frame on screen (global), the flight's destination and the start of the way back.
        let onCardFrame: (CGRect) -> Void
        let onClose: () -> Void
    }

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cardID: String
    var hero: Hero?
    @State private var showingColor = false
    /// The summary and list slide in after the card lands, and out before it flies back.
    @State private var contentShown = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let data = app.snapshot()
        if let card = data.cards.first(where: { $0.id == cardID }) {
            let today = LocalDate(.now, calendar: .current)
            let model = CardDetailModel(cardID: cardID, transactions: data.transactions, today: today)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let cardFace = face(card, model, today)
                    if let hero {
                        cardFace.opacity(hero.cardShown ? 1 : 0)
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { hero.onCardFrame($0) }
                    } else {
                        cardFace
                    }
                    if hero == nil || contentShown {
                        VStack(alignment: .leading, spacing: 0) {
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
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 30)))
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, hero == nil ? Theme.gutter : 64)
                .padding(.bottom, Theme.gutter)
            }
            .background(hero == nil ? Theme.background : .clear)
            .overlay(alignment: .top) {
                if hero != nil { heroBar(card).opacity(contentShown ? 1 : 0) }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if hero == nil {
                    if card.needsAttention {
                        Button("Reconnect") { Task { await reconnect(card) } }.tint(.orange)
                    }
                    Button { showingColor = true } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Card options")
                }
            }
            // Mirrors closing: the card lands first, then the summary and list come in.
            // `initial`: with Reduce Motion the card is shown from the start (no flight to wait for).
            .onChange(of: hero?.cardShown ?? false, initial: true) { _, shown in
                if shown { withAnimation(WalletHero.details) { contentShown = true } }
            }
            .sheet(isPresented: $showingColor) {
                CardColorSheet(card: card, bankColor: bankItem(card)?.primaryColorHex, onRemoved: { close() }).presentationDetents([.medium, .large])
            }
        } else {
            ContentUnavailableView("Card not found", systemImage: "creditcard")
        }
    }

    private func face(_ card: Card, _ model: CardDetailModel, _ today: LocalDate) -> CardFace {
        CardFace(card: card, bankLogo: bankItem(card)?.logoPNG, spent: model.spentThisMonth, monthName: today.monthKey.shortName)
    }

    /// Back and options for the hero layer (the Wallet hides its navigation bar).
    private func heroBar(_ card: Card) -> some View {
        HStack {
            Button(action: close) { BannerButtonLabel(systemImage: "chevron.left", onLight: true) }
                .accessibilityLabel("Back")
            Spacer()
            if card.needsAttention {
                Button("Reconnect") { Task { await reconnect(card) } }.font(.subheadline.weight(.semibold)).tint(.orange)
            }
            Button { showingColor = true } label: { BannerButtonLabel(systemImage: "ellipsis", onLight: true) }
                .accessibilityLabel("Card options")
        }
        .padding(.horizontal, Theme.gutter - 2)
    }

    /// Content fades first, then the card flies back to the stack.
    private func close() {
        guard let hero else { dismiss(); return }
        withAnimation(WalletHero.details) { contentShown = false } completion: { hero.onClose() }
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
                CategoryBreakdown(slices: m.breakdown)
            }
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}
