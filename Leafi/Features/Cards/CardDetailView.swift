import SwiftUI

/// One card: this month's spending, category split and its transactions (CD-1, CD-2).
struct CardDetailView: View {
    /// Presented as a layer over the Wallet. The Wallet flies a copy of the card in and out and
    /// times everything; this page says where its card sits and follows along.
    struct Hero {
        /// False while the Wallet's copy is flying, so only one card is ever drawn.
        let cardShown: Bool
        /// The summary, list and buttons; they come in while the card is still flying.
        let contentShown: Bool
        /// On the way home everything but the card leaves the screen the way the Wallet's own
        /// content does: the buttons up and out the top, the summary and list down and out the bottom.
        var leaving = false
        /// Bumped by the Wallet's nav bar, which owns the options button over this page.
        var optionsRequest = 0
        /// The card's frame on screen (global), the flight's destination and the start of the way back.
        let onCardFrame: (CGRect) -> Void
        let onClose: () -> Void
    }

    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cardID: String
    var hero: Hero?
    @State private var showingColor = false
    /// How far the page is being swiped back from the left edge.
    @State private var swipe: CGFloat = 0
    @State private var pageHeight: CGFloat = 900
    private var leaving: Bool { hero?.leaving ?? false }
    private var contentShown: Bool { hero?.contentShown ?? true }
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
                    if contentShown {
                        VStack(alignment: .leading, spacing: 0) {
                            summary(model, month: today.monthKey).padding(.top, 12)
                            // Lazy, like the Wallet's list: one real card can have hundreds of transactions.
                            LazyVStack(alignment: .leading, spacing: 0) {
                                ForEach(model.dayGroups) { group in
                                    SectionHeader(title: DayGroup.label(for: group.day, today: today), trailing: MoneyFormat.transaction(group.net))
                                    RowGroup {
                                        ForEach(group.transactions) { t in
                                            NavigationLink(value: t) { TransactionRow(transaction: t, card: nil) }.buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 30)))
                        .offset(y: leaving ? pageHeight : 0)
                        .blur(radius: leaving ? 12 : 0)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, hero == nil ? Theme.gutter : 64)
                .padding(.bottom, Theme.gutter)
            }
            .background(hero == nil ? Theme.background : .clear)
            .overlay(alignment: .top) {
                if hero != nil {
                    heroBar(card).opacity(contentShown ? 1 : 0)
                        .offset(y: leaving ? -pageHeight : 0)
                        .blur(radius: leaving ? 12 : 0)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pageHeight = $0 }
            .onChange(of: hero?.optionsRequest ?? 0) { showingColor = true }
            // Swiping from the left edge drags the page with the finger; let go far enough (or fast
            // enough) and the card flies home from wherever it is, otherwise the page springs back.
            .offset(x: swipe)
            .scaleEffect(1 - min(swipe, 400) / 4000, anchor: .trailing)
            .overlay(alignment: .leading) {
                if hero != nil, contentShown {
                    Color.clear.frame(width: 24).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 8, coordinateSpace: .global)
                            .onChanged { swipe = max(0, $0.translation.width) }
                            .onEnded { value in
                                if value.translation.width > 120 || value.predictedEndTranslation.width > 300 { close() }
                                else { withAnimation(WalletHero.flight) { swipe = 0 } }
                            })
                        .accessibilityHidden(true)
                }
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
    /// Back and options are the Wallet's nav bar, fixed above this page; only Reconnect sits here,
    /// between them.
    private func heroBar(_ card: Card) -> some View {
        HStack {
            if card.needsAttention {
                Button("Reconnect") { Task { await reconnect(card) } }.font(.subheadline.weight(.semibold)).tint(.orange)
            }
        }
        .frame(maxWidth: .infinity, minHeight: BannerButton.hitSize)
    }

    /// The Wallet fades the details while the card flies back, in one motion.
    private func close() {
        guard let hero else { dismiss(); return }
        hero.onClose()
    }

    /// PL-7: re-login through update mode, then sync.
    private func reconnect(_ card: Card) async {
        if app.isUsingFallbackStore, !app.reopenRealStoreIfNeeded() { return }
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
