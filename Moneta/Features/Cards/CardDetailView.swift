import SwiftUI

/// One card: this month's spending, category split and its transactions (CD-1, CD-2).
struct CardDetailView: View {
    /// Presented as a layer over the Wallet with the card flying in from the stack.
    struct Hero {
        let namespace: Namespace.ID
        /// False for the first frame: the card stays pinned on the stack card it flies from.
        var flown = true
        let onClose: () -> Void
    }

    @Environment(AppModel.self) private var app
    let cardID: String
    var hero: Hero?
    @State private var showingColor = false
    /// The summary and list slide in after the card lands, and out before it flies back.
    @State private var contentShown = false
    /// While the card flies in it is drawn above the scroll view (a scroll view that has just
    /// appeared gives the flight no start frame); once it lands it moves into the scroll view.
    @State private var landed = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let _ = app.revision
        if let card = (try? app.ledger.cards())?.first(where: { $0.id == cardID }) {
            let today = LocalDate(.now, calendar: .current)
            let model = CardDetailModel(cardID: cardID, transactions: (try? app.ledger.transactions()) ?? [], today: today)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let cardFace = face(card, model, today)
                    if let hero {
                        if landed {
                            cardFace.matchedGeometryEffect(id: WalletHero.cardID(card.id), in: hero.namespace)
                                .transition(.identity)
                        } else {
                            cardFace.hidden()
                        }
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
                        .transition(.opacity.combined(with: .offset(y: 30)))
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, hero == nil ? Theme.gutter : 64)
                .padding(.bottom, Theme.gutter)
            }
            .background(hero == nil ? Theme.background : .clear)
            .overlay(alignment: .top) {
                if let hero, !landed {
                    // While pinned on the stack card, that card's shadow is the one showing.
                    face(card, model, today, shadow: hero.flown).matchedGeometryEffect(id: WalletHero.cardID(card.id), in: hero.namespace, isSource: hero.flown)
                        .transition(.identity)
                        .padding(.horizontal, Theme.gutter)
                        .padding(.top, 64)
                }
            }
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
            .onAppear {
                guard hero != nil else { return }
                // Mirrors closing: the card lands first, then the summary and list come in.
                DispatchQueue.main.asyncAfter(deadline: .now() + WalletHero.flightDuration) {
                    var still = Transaction(); still.disablesAnimations = true
                    withTransaction(still) { landed = true }
                    withAnimation(WalletHero.details) { contentShown = true }
                }
            }
            .sheet(isPresented: $showingColor) {
                CardColorSheet(card: card, bankColor: bankItem(card)?.primaryColorHex, onRemoved: { close() }).presentationDetents([.medium, .large])
            }
        } else {
            ContentUnavailableView("Card not found", systemImage: "creditcard")
        }
    }

    private func face(_ card: Card, _ model: CardDetailModel, _ today: LocalDate, shadow: Bool = true) -> CardFace {
        CardFace(card: card, bankLogo: bankItem(card)?.logoPNG, spent: model.spentThisMonth, monthName: today.monthKey.shortName, showsShadow: shadow)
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
        withAnimation(WalletHero.details) { contentShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + WalletHero.detailsDuration) { hero.onClose() }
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
