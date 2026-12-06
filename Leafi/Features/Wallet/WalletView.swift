import SwiftUI

/// Home screen: cards, spending and transactions (W-1 to W-8).
struct WalletView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// The Wallet is on screen (its tab is showing), so the nature scene may animate.
    @State private var onScreen = false
    @State private var filter: WalletFilter = .all
    @ScaledMetric(relativeTo: .subheadline) private var stripHeight = WalletModel.baseOffset
    /// Measured top and width of the card stack, in BannerScreen's space.
    @State private var stackTop: CGFloat = 200
    @State private var cardWidth: CGFloat = 370
    @State private var addingCard = false
    /// The card page's layer is up (see-through until its card lands).
    @State private var selectedCardID: String?
    /// The stack card whose copy is away: flying, or showing on the card page.
    @State private var hiddenCardID: String?
    /// The card page shows its own card (the copy has landed).
    @State private var landedCardID: String?
    @State private var flight: CardFlight?
    /// Everything but the open card has moved off screen: what's above it up and out the top, what's
    /// below it down and out the bottom (with Reduce Motion it fades in place instead).
    @State private var screenAway = false
    @State private var frames = CardFrames()
    @State private var screenHeight: CGFloat = 900
    /// The cards lying on top of the open card, drawn above its flying copy while they move, so it
    /// slides out from under them and back under them.
    @State private var raisedCards: [RaisedCard] = []
    /// With Reduce Motion, the other cards fade out instead of moving.
    @State private var othersFaded = false
    /// A card being reordered: held until it lifted, now following the finger.
    @State private var drag: CardDrag?
    /// How far the held card has moved; kept apart from `drag` so it follows the finger without
    /// animation while the other cards spring into their new places.
    @State private var dragDY: CGFloat = 0
    /// Cards the held card has just passed on its way up. They have to end up in front of it, so
    /// they first slip down underneath it, out of sight behind the front of the stack, and then
    /// rise back up into their new place.
    /// Where each dips to: behind the front card, or, for a card becoming the front card itself,
    /// just past the held card's bottom edge, so it can come back up over it without a pop.
    @State private var dipping: [String: CGFloat] = [:]
    /// Bumped by the nav bar's options button to open the card page's options.
    @State private var cardOptionsRequest = 0
    /// Set as a drag ends, so the lift's own tap doesn't also open the card.
    @State private var justReordered = false
    /// The card page's summary, list and buttons are showing.
    @State private var detailsShown = false
    /// The card page's details are leaving the screen with the card on its way home.
    @State private var detailsLeaving = false
    @Namespace private var glass
    @State private var addingExpense = false
    /// Screen positions of the scrolling filter pills and the pinned bar's pills.
    /// Set for the Search tab: the same Wallet, searching. As it appears the summary and cards
    /// slide up and away, the list rises and the filters stay pinned at the top; the system's glass
    /// search field sits above the keyboard.
    var searchText: Binding<String>? = nil
    var onAddAccount: () -> Void = {}
    /// Search tab only: the summary and cards have slid away.
    @State private var collapsed = false
    /// Scroll position and the card stack's place on screen, for the few views that follow them
    /// (nature scene, add button). Kept out of the Wallet's own state so scrolling doesn't
    /// redraw the Wallet.
    @State private var scroll = WalletScroll()

    private var isSearchTab: Bool { searchText != nil }
    private var query: String { searchText?.wrappedValue ?? "" }

    var body: some View {
        let _ = app.revision
        let wallet = makeModel(search: query)
        let loading = app.isFirstLoad && wallet.cards.isEmpty
        let empty = wallet.cards.isEmpty && !loading
        NavigationStack {
            BannerScreen(health: wallet.health, bannerHeight: bannerEnd(wallet), fade: BannerLayout.defaultFade, ambient: true,
                         glowHidden: screenAway, backdrop: false,
                         onScroll: { [scroll] in scroll.offset = $0 }) {
                // The empty Wallet is just the add-card prompt, centred on the screen.
                if !collapsed && !empty {
                    header(wallet, showsSummary: !wallet.cards.isEmpty || loading).skeleton(loading).away(screenAway, drift: -drift, fades: reduceMotion)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            } content: {
                Group {
                if let message = app.syncMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius)).padding(.top, 12)
                }
                if let notice = NeedsAttention(cards: wallet.cards) {
                    NeedsAttentionNotice(notice: notice) { open(notice.firstCard.id) }
                }
                }
                .away(screenAway, drift: -drift, fades: reduceMotion)
                if wallet.cards.isEmpty && !loading {
                    emptyState
                } else {
                    Group {
                        if !collapsed {
                            stack(loading ? Placeholder.wallet : wallet).padding(.top, 16).skeleton(loading)
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(BannerScreen<EmptyView, EmptyView>.space)) } action: {
                                    stackTop = $0.minY + 16
                                    cardWidth = $0.width
                                }
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY + 16 } action: { [scroll] in scroll.stackTop = $0 }
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        Group {
                            pills(wallet).padding(.top, 14)
                                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY + 14 } action: { [scroll] in scroll.pillsTop = $0 }
                            if filter == .recurring {
                                comingUp(wallet)
                            } else {
                                list(loading ? Placeholder.wallet : wallet).skeleton(loading)
                            }
                        }
                        .away(screenAway, drift: drift, fades: reduceMotion)
                    }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { screenHeight = $0 }
            // The animated nature scene behind everything (day or night, with the system's mode). It
            // fades away while a card is open, leaving the plain page colour the card page sits on.
            .background {
                ZStack {
                    Theme.background.ignoresSafeArea()
                    NatureBackdrop(scroll: scroll,
                                   animated: onScreen && scenePhase == .active && !reduceMotion && !screenAway,
                                   hasStack: !collapsed && !wallet.cards.isEmpty)
                        .opacity(screenAway ? 0 : 1)
                }
            }
            // The finger moves the held card, not the page; and the empty Wallet doesn't scroll.
            .scrollDisabled(drag != nil || empty)
            .sensoryFeedback(.impact(weight: .medium), trigger: drag?.id) { _, new in new != nil }
            .sensoryFeedback(.selection, trigger: drag?.to)
            // One blur over the scroll view (screen-sized), not one per section.
            .blur(radius: screenAway && !reduceMotion ? 12 : 0)
            .overlay(alignment: .top) {
                // Always laid out so its pill row can be measured; hidden (also from VoiceOver) until
                // pinned. Only the overlay follows the pinned state, so scrolling doesn't rebuild the Wallet.
                PinnedOverlay(scroll: scroll, enabled: !wallet.cards.isEmpty) { pinnedBar(wallet) }
                .away(screenAway, drift: -drift, fades: reduceMotion)
                .blur(radius: screenAway && !reduceMotion ? 12 : 0)
            }
            // The card page opens as a layer above the Wallet, so the Wallet never re-lays out
            // underneath it and the tapped card can fly smoothly.
            .accessibilityHidden(selectedCardID != nil)
            .overlay {
                if let id = selectedCardID {
                    CardDetailView(cardID: id, hero: .init(cardShown: landedCardID == id, contentShown: detailsShown, leaving: detailsLeaving, optionsRequest: cardOptionsRequest,
                                                           onCardFrame: { frames.detailCard = $0 },
                                                           onClose: { close(id) }))
                }
            }
            .overlay {
                if let flight, let card = wallet.cards.first(where: { $0.id == flight.cardID }) {
                    FlyingCard(face: face(card, wallet), flight: flight).id(flight.id)
                }
            }
            .overlay {
                if !raisedCards.isEmpty {
                    RaisedCards(cards: raisedCards.compactMap { r in wallet.cards.first { $0.id == r.id }.map { (face($0, wallet), r.frame) } },
                                shift: screenAway ? drift : 0)
                        .blur(radius: screenAway && !reduceMotion ? 12 : 0)
                }
            }
            .overlay(alignment: .top) { if !isSearchTab { navBar(empty: empty) } }
            .refreshable { await app.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $addingCard) { AddManualCardSheet() }
            .sheet(isPresented: $addingExpense) { AddExpenseSheet(cards: wallet.cards) }
            .navigationDestination(for: Card.self) { card in CardDetailView(cardID: card.id) }
            .navigationDestination(for: CardTransaction.self) { t in TransactionDetailView(transactionID: t.id) }
            .navigationDestination(for: RecurringRoute.self) { _ in RecurringView() }
        }
        // The Search tab: the summary and cards slide up as it appears; back in place next time.
        .onAppear {
            guard isSearchTab else { return }
            collapsed = false
            DispatchQueue.main.async { withAnimation(reduceMotion ? WalletHero.crossfade : WalletHero.flight) { collapsed = true } }
        }
        .onDisappear { if isSearchTab { collapsed = false } }
        .onAppear { onScreen = true }
        .onDisappear { onScreen = false }
    }


    /// How far the rest of the Wallet travels while a card is open: a full screen, so it leaves the
    /// frame. Nothing moves with Reduce Motion.
    private var drift: CGFloat { reduceMotion ? 0 : screenHeight }

    /// One motion: at the tap the card lifts off and flies to the card page while everything else
    /// leaves the screen, what's above it up and what's below it down, and the details rise in before
    /// the card has landed. The page goes up (see-through) first, so its card slot is laid out by the
    /// time the flight starts a moment later.
    private func open(_ cardID: String) {
        guard selectedCardID == nil, flight == nil, drag == nil, !justReordered else { return }
        selectedCardID = cardID
        if reduceMotion {
            // Nothing moves: the stack fades out as the page and its card fade in.
            withAnimation(WalletHero.crossfade) {
                hiddenCardID = cardID; othersFaded = true; screenAway = true; landedCardID = cardID; detailsShown = true
            }
            return
        }
        DispatchQueue.main.async { fly(cardID) }
    }

    private func fly(_ cardID: String) {
        guard let from = frames.stackCards[cardID], let to = frames.detailCard else { return reset() }
        hiddenCardID = cardID   // the copy takes its place in the same frame
        raisedCards = cardsOnTop(of: cardID)
        let openingID = UUID()
        flight = CardFlight(id: openingID, cardID: cardID, from: from, to: to) {
            // A replaced flight's copy still reports landing when it's removed: ignore it.
            guard flight?.id == openingID else { return }
            flight = nil
            landedCardID = cardID
        }
        withAnimation(WalletHero.flight) { screenAway = true }
        withAnimation(WalletHero.details.delay(WalletHero.detailsLead)) { detailsShown = true }
    }

    /// Mirrors opening, in one motion: the details fade as the card flies back to its place and
    /// everything else comes back in from the edges, the cards on top of it settling over it.
    private func close(_ cardID: String) {
        // One transition at a time: back does nothing while a card is still in the air.
        guard flight == nil else { return }
        // Its stack slot: the card is hidden there but still laid out.
        guard let from = frames.detailCard, let to = frames.stackCards[cardID] else { return reset() }
        if reduceMotion {
            withAnimation(WalletHero.crossfade) {
                landedCardID = nil; selectedCardID = nil; hiddenCardID = nil; othersFaded = false
                screenAway = false; detailsShown = false
            }
            return
        }
        landedCardID = nil
        let closingID = UUID()
        flight = CardFlight(id: closingID, cardID: cardID, from: from, to: to) {
            guard flight?.id == closingID else { return }   // a stale copy's landing: ignore
            flight = nil
            hiddenCardID = nil
            selectedCardID = nil
            raisedCards = []   // the stack's own cards sit exactly where these copies stopped
            detailsShown = false
            detailsLeaving = false
        }
        // The page's details leave for the edges as the Wallet's come back from them.
        withAnimation(WalletHero.flight) { screenAway = false; detailsLeaving = true }
    }

    /// If a frame was never measured, skip the animation rather than strand a half-open card.
    private func reset() {
        selectedCardID = nil; landedCardID = nil; hiddenCardID = nil; flight = nil
        screenAway = false; othersFaded = false; detailsShown = false; detailsLeaving = false; raisedCards = []
    }

    /// The cards drawn over this one in the stack, with their places on screen.
    private func cardsOnTop(of cardID: String) -> [RaisedCard] {
        let cards = makeModel().cards
        guard let index = cards.firstIndex(where: { $0.id == cardID }) else { return [] }
        return cards[(index + 1)...].compactMap { c in frames.stackCards[c.id].map { RaisedCard(id: c.id, frame: $0) } }
    }

    private func face(_ card: Card, _ w: WalletModel) -> CardFace {
        CardFace(card: card, bankLogo: logo(for: card), spent: w.spent(on: card.id), monthName: w.today.monthKey.shortName)
    }

    private var cardHeight: CGFloat { CardFace.height(forWidth: cardWidth) }

    /// The glow reaches into the front card, so it grows with the stack.
    private func bannerEnd(_ w: WalletModel) -> CGFloat {
        let count = max(w.cards.count, 1)
        return BannerLayout.walletSolidEnd(stackTop: stackTop, cardCount: count,
                                           stripOffset: WalletModel.stackOffset(cardCount: count, base: stripHeight), cardHeight: cardHeight)
    }

    /// The Wallet tab passes no search text; the Search tab passes what's typed.
    private func makeModel(search: String = "") -> WalletModel {
        let data = app.snapshot()
        return WalletModel(cards: data.cards, transactions: data.transactions,
                    plans: Features.budgets ? (try? app.ledger.budgetPlans()) ?? [] : [], today: LocalDate(.now, calendar: .current),
                    filter: filter, search: search)
    }

    // MARK: Header (W-1)

    private func header(_ w: WalletModel, showsSummary: Bool) -> some View {
        // No title: the month's spending is the first thing on the screen. Room is kept on the
        // right for the add button, which floats there.
        VStack(alignment: .leading, spacing: 0) {
            // With the nature scene, everything starts lower to give its branch room.
            Color.clear.frame(height: NatureLayout.contentInset)
            // Nothing to sum before any card is added; the row still holds the add button's place.
            if showsSummary {
                WalletSummaryTile(spent: w.walletTotal, month: w.today.monthKey, totals: w.plans.isEmpty ? nil : w.budgetTotals)
                    .padding(.trailing, BannerButton.hitSize + 8)
            } else {
                Color.clear.frame(height: BannerButton.hitSize)
            }
        }
    }

    /// The buttons at the top, fixed in place over the Wallet and the card page, in Liquid Glass.
    /// (Search is its own button in the tab bar.) Opening a card, add turns into the card's options
    /// button and back grows out of the glass on the left; only the content moves. Closing runs it
    /// in reverse. With Reduce Motion the glass fades instead.
    private func navBar(empty: Bool) -> some View {
        let onCard = screenAway && selectedCardID != nil
        let glassTransition: GlassEffectTransition = reduceMotion ? .materialize : .matchedGeometry
        return GlassEffectContainer(spacing: 8) {
            HStack(spacing: 0) {
                if onCard {
                    Button { if let id = selectedCardID { close(id) } } label: { navGlyph("chevron.left") }
                        .glassEffect(.regular.interactive(), in: .circle)
                        .glassEffectID("back", in: glass)
                        .glassEffectTransition(glassTransition)
                        .accessibilityLabel("Back")
                }
                Spacer()
                HStack(spacing: 8) {
                    Group {
                        if onCard {
                            Button { cardOptionsRequest += 1 } label: { navGlyph("ellipsis") }
                                .accessibilityLabel("Card options")
                        } else if !empty {
                            // (Hidden on the empty Wallet: the prompt itself adds the first card.)
                            Menu {
                                Button("Link a bank account", systemImage: "building.columns", action: onAddAccount)
                                Button("Add a manual card", systemImage: "creditcard") { addingCard = true }
                                Button("Add an expense", systemImage: "square.and.pencil") { addingExpense = true }
                            } label: { navGlyph("plus") }
                            .accessibilityLabel("Add")
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
                    .glassEffect(.regular.interactive(), in: .circle)
                    .glassEffectID("action", in: glass)
                }
            }
        }
        .padding(.horizontal, Theme.gutter)
        // Level with the (moved-down) summary and scrolling away with it; on a card page it stays at
        // the top as the card's options button, rising there with the flight.
        .modifier(RidesWithScroll(scroll: scroll, inset: onCard ? 0 : NatureLayout.contentInset, follows: !onCard))
    }

    /// A nav button's glyph, sized to the 44 pt glass circle around it.
    private func navGlyph(_ name: String) -> some View {
        Image(systemName: name)
            .font(.body.weight(.semibold)).foregroundStyle(Color.primary)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // fixed-size circle
            .frame(width: BannerButton.hitSize, height: BannerButton.hitSize)
            .contentShape(Circle())
    }

    /// The filter pills (and the budget line, with budgets on), pinned once the pills scroll up to
    /// the top. They run the full width: the add button scrolls away with the summary.
    private func pinnedBar(_ w: WalletModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if !w.plans.isEmpty {
                Text(WalletHeader.pinnedSummary(spent: w.walletTotal, left: w.budgetsLeft))
                    .font(.footnote.weight(.medium)).foregroundStyle(Theme.secondaryText).monospacedDigit()
            }
            pills(w)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { [scroll] in scroll.pinnedPillsTop = $0 }
        }
        .padding(.horizontal, Theme.gutter)
        // Kept just clear of the status bar: a scroll view touching the safe area's edge stretches up
        // under the status bar and then pads its content by it too, dropping the pills below the bar.
        .padding(.top, 4)
        .padding(.bottom, 10)
        // The same soft blur the system puts under the status bar, carried down past the pills and
        // fading out, so the filters sit inside it rather than on a hard-edged bar.
        .background {
            Rectangle().fill(.ultraThinMaterial)
                .mask {
                    VStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
                    }
                }
                .padding(.bottom, -28)
                .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: Cards (W-2, W-3)

    private func stack(_ w: WalletModel) -> some View {
        let offset = WalletModel.stackOffset(cardCount: w.cards.count, base: stripHeight)
        return ZStack(alignment: .top) {
            let openIndex = w.cards.firstIndex { $0.id == hiddenCardID }
            ForEach(Array(w.cards.enumerated()), id: \.element.id) { index, card in
                // While a card is open, the cards behind it leave the top of the screen with the
                // header; the cards on top of it are drawn as raised copies above the flying card and
                // leave the bottom with the transactions, so here they're hidden.
                let behind = openIndex.map { index < $0 } ?? false
                let raised = raisedCards.contains { $0.id == card.id }
                // While reordering, the others take their places in the new order around the held card.
                let held = drag?.id == card.id
                let slot = drag.map { slotWhileDragging(card.id, $0, ids: w.cards.map(\.id)) } ?? index
                Button { open(card.id) } label: {
                    face(card, w)
                        // Swapped at once for the flying copy, drawn in the same spot.
                        .opacity(hiddenCardID == card.id ? 0 : 1)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames.stackCards[card.id] = $0 }
                }
                .buttonStyle(CardPressStyle())
                .opacity(raised || (othersFaded && openIndex != nil && index != openIndex) ? 0 : 1)
                .offset(y: behind && screenAway ? -drift : 0)
                .scaleEffect(held ? 1.03 : 1)
                .offset(y: held ? CGFloat(index) * offset + dragDY
                        : dipping[card.id] ?? CGFloat(slot) * offset)
                // Layered by where it is: cards nearer the front still lie over the held card, and it
                // passes over or under each neighbour as it crosses that card's place.
                .zIndex(held && offset > 0 ? (CGFloat(index) * offset + dragDY) / offset
                        : dipping[card.id] != nil ? -1 : Double(slot))
                .simultaneousGesture(reorder(card.id, index: index, step: offset, count: w.cards.count),
                                     including: selectedCardID == nil ? .all : .none)
                .accessibilityAction(named: "Move up") { move(card.id, by: -1, in: w.cards) }
                .accessibilityAction(named: "Move down") { move(card.id, by: 1, in: w.cards) }
            }
        }
        // Always the full width on offer. The card width is measured from this frame and the height
        // follows from it, so a frame that hugged its cards could lock in a narrow width: with one
        // card, a small early measurement kept itself going and the card drew at half width.
        .frame(maxWidth: .infinity)
        .frame(height: WalletModel.stackHeight(cardCount: w.cards.count, base: stripHeight, cardHeight: cardHeight), alignment: .top)
    }

    // MARK: Reordering

    /// Hold a card until it lifts, then drag it up or down the stack; the others slide to make room.
    private func reorder(_ cardID: String, index: Int, step: CGFloat, count: Int) -> some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                guard case .second(true, let moved) = value, step > 0 else { return }
                if drag == nil {
                    dragDY = 0
                    withAnimation(WalletHero.lift) { drag = CardDrag(id: cardID, from: index, to: index) }
                }
                let dy = moved?.translation.height ?? 0
                var still = Transaction(); still.disablesAnimations = true
                withTransaction(still) { dragDY = dy }
                let to = min(max(Int(((CGFloat(index) * step + dy) / step).rounded()), 0), count - 1)
                guard let current = drag, to != current.to else { return }
                if to < current.to {
                    // Moving up: the cards it passes go down under it, then come back up in front.
                    let ids = (to..<current.to).map { slotWhileDraggingID(at: $0, current) }
                    var next = current; next.to = to
                    let heldTop = CGFloat(index) * step + dy
                    let targets = Dictionary(uniqueKeysWithValues: ids.map { id in
                        // A card with others in front of it hides behind the front card; one that
                        // becomes the front card has nothing to hide behind, so it clears the held card.
                        let becomesFront = slotWhileDragging(id, next, ids: makeModel().cards.map(\.id)) == count - 1
                        return (id, becomesFront ? heldTop + cardHeight + 8 : CGFloat(count - 1) * step)
                    })
                    withAnimation(WalletHero.dip) { dipping.merge(targets) { _, new in new }; drag?.to = to } completion: {
                        withAnimation(WalletHero.shuffle) { for id in ids { dipping[id] = nil } }
                    }
                } else {
                    withAnimation(WalletHero.shuffle) { drag?.to = to }
                }
            }
            .onEnded { _ in drop() }
    }

    /// Where a card sits while another is held: the stack in the new order the drag proposes.
    private func slotWhileDragging(_ cardID: String, _ drag: CardDrag, ids: [String]) -> Int {
        var order = ids
        order.removeAll { $0 == drag.id }
        order.insert(drag.id, at: min(drag.to, order.count))
        return order.firstIndex(of: cardID) ?? 0
    }

    /// The card at a slot of the stack in the order the drag currently proposes.
    private func slotWhileDraggingID(at slot: Int, _ drag: CardDrag) -> String {
        var order = makeModel().cards.map(\.id)
        order.removeAll { $0 == drag.id }
        order.insert(drag.id, at: min(drag.to, order.count))
        return order[min(slot, order.count - 1)]
    }

    /// Saves the new order and lets the held card settle into its slot.
    private func drop() {
        guard let drag else { return }
        justReordered = true
        withAnimation(WalletHero.settle) {
            if drag.to != drag.from {
                var ids = makeModel().cards.map(\.id)
                ids.removeAll { $0 == drag.id }
                ids.insert(drag.id, at: min(drag.to, ids.count))
                try? app.ledger.setCardOrder(ids)
                app.didEdit()
            }
            self.drag = nil
            dragDY = 0
            dipping = [:]
        }
        // The press that ends a drag also finishes the card's button tap; ignore that one.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { justReordered = false }
    }

    /// VoiceOver's way to reorder: move a card one place toward the back (-1) or front (+1).
    private func move(_ cardID: String, by delta: Int, in cards: [Card]) {
        var ids = cards.map(\.id)
        guard let i = ids.firstIndex(of: cardID), ids.indices.contains(i + delta) else { return }
        ids.swapAt(i, i + delta)
        withAnimation(WalletHero.settle) {
            try? app.ledger.setCardOrder(ids)
            app.didEdit()
        }
    }

    private func logo(for card: Card) -> Data? {
        let id = card.itemID
        return try? app.context.fetch(.init(predicate: #Predicate<PlaidItemRecord> { $0.itemID == id })).first?.logoPNG
    }

    // MARK: Filters and list (W-4, W-5)

    private func pills(_ w: WalletModel) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(w.filters) { f in FilterPill(title: f.title, isSelected: f == filter) { filter = f } }
            }
        }
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: filter)
    }

    @ViewBuilder private func list(_ w: WalletModel) -> some View {
        let groups = w.dayGroups
        if groups.isEmpty {
            Text(query.isEmpty ? "No transactions yet." : "Nothing matches “\(query)”.").foregroundStyle(Theme.secondaryText)
                .frame(maxWidth: .infinity).padding(.vertical, 24)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius)).padding(.top, 10)
        }
        // Lazy: only the days near the screen exist. A real account has a thousand or more
        // transactions; building, hit-testing and drawing every row made scrolling lag. (Only the
        // list is lazy: the summary, cards and filters above stay ordinary views.)
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(groups) { group in
                SectionHeader(title: DayGroup.label(for: group.day, today: w.today), trailing: MoneyFormat.transaction(group.net))
                RowGroup {
                    ForEach(group.transactions) { t in
                        NavigationLink(value: t) { TransactionRow(transaction: t, card: w.card(for: t)) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // W-6
    @ViewBuilder private func comingUp(_ w: WalletModel) -> some View {
        let streams = (try? app.ledger.recurringStreams()) ?? []
        HStack {
            Text("Coming up").font(.subheadline.weight(.semibold))
            Spacer()
            NavigationLink("All recurring ›", value: RecurringRoute()).font(.subheadline.weight(.medium)).tint(Theme.accent)
        }
        .padding(.horizontal, 4).padding(.top, 16).padding(.bottom, 6)
        let next = Upcoming.next(3, from: streams, today: w.today)
        if next.isEmpty {
            Text("No upcoming bills.").foregroundStyle(Theme.secondaryText).frame(maxWidth: .infinity).padding(.vertical, 20)
        } else {
            RowGroup {
                ForEach(next) { s in StreamRow(stream: s, card: w.cards.first { $0.id == s.accountID }, date: s.predictedNextDate).padding(.vertical, 6) }
            }
        }
    }

    /// No cards yet: one card-shaped prompt in the middle of the screen; tapping anywhere on it
    /// starts linking a bank.
    /// Fills the visible screen (between the status bar and the tab bar) with the prompt in the
    /// middle; the page doesn't scroll while it shows.
    private var emptyState: some View {
        Button(action: onAddAccount) { EmptyCardPrompt() }
            .buttonStyle(CardPressStyle())
            .containerRelativeFrame(.vertical, alignment: .center)
    }
}

/// Shapes shown while the first load runs (E-15).
enum Placeholder {
    static let wallet: WalletModel = {
        let card = { (id: String) in Card(id: id, itemID: id, name: "Card name", bankName: "Bank", mask: "0000", colorHex: "#8E8E93", countsTowardBudgets: true, needsAttention: false, sortOrder: 0) }
        let today = LocalDate(.now, calendar: .current)
        let rows = (0..<6).map { CardTransaction(id: "p\($0)", accountID: "a", amount: 10, date: today, merchantName: "Merchant name", category: .other) }
        return WalletModel(cards: [card("a"), card("b"), card("c")], transactions: rows, plans: [], today: today)
    }()
}

/// Presses a stack card without dimming it: a dimmed card would flash back to full color
/// just as it lifts off to open.
private struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Where the cards are on screen (global), written as they lay out. A plain class, so writing
/// to it (on every scroll) doesn't redraw the Wallet.
@MainActor
final class CardFrames {
    var stackCards: [String: CGRect] = [:]
    var detailCard: CGRect?
}

/// One trip of a card between the stack and the card page.
struct CardFlight: Identifiable {
    var id = UUID()
    let cardID: String
    let from: CGRect
    let to: CGRect
    let onLanded: () -> Void
}

/// A copy of the card, drawn above everything. It is laid out once at its destination and moved
/// there with offset and scale only (transforms, so its text never re-lays out mid-flight). It
/// starts from `from` and animates from its own `onAppear`, so the start position is always drawn
/// first however long the main thread is busy.
private struct FlyingCard: View {
    let face: CardFace
    let flight: CardFlight
    @State private var arrived = false

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let end = flight.to.offsetBy(dx: -origin.x, dy: -origin.y)
            let now = (arrived ? flight.to : flight.from).offsetBy(dx: -origin.x, dy: -origin.y)
            face.frame(width: end.width, height: end.height)
                .scaleEffect(end.width > 0 ? now.width / end.width : 1)
                .position(x: end.midX, y: end.midY)
                .offset(x: now.midX - end.midX, y: now.midY - end.midY)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            // `.removed`: hand over only once the spring has fully settled. At its logical end it can
            // still be a point or two short, and swapping then shows as a small snap into place.
            withAnimation(WalletHero.flight, completionCriteria: .removed) { arrived = true } completion: { flight.onLanded() }
        }
    }
}

/// A card being reordered: where it started and the slot it would drop into now.
struct CardDrag: Equatable {
    let id: String
    let from: Int
    var to: Int
}

/// A stack card that lies on top of the open card, and its place on screen.
struct RaisedCard: Identifiable {
    let id: String
    let frame: CGRect
}

/// Copies of the cards lying on top of the open card, drawn above its flying copy so it passes
/// under them, at their stack places (global coordinates), moved down by `shift`. The shift is
/// applied to the cards, not this layer: moving the layer would move its own origin too, and the
/// global placement would cancel it out.
private struct RaisedCards: View {
    let cards: [(face: CardFace, frame: CGRect)]
    let shift: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                card.face.frame(width: card.frame.width, height: card.frame.height)
                    .position(x: card.frame.midX - origin.x, y: card.frame.midY - origin.y)
                    .offset(y: shift)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The Wallet's scroll position and where its card stack sits on screen. Only the views that
/// follow them read these, so a scroll updates those alone.
@Observable @MainActor
final class WalletScroll {
    var offset: CGFloat = 0
    var stackTop: CGFloat?
    /// Where the scrolling filter row and the pinned bar's row are on screen. They change on every
    /// scroll frame, so they're kept out of view of SwiftUI; only `pinned` is watched.
    @ObservationIgnored var pillsTop: CGFloat = .infinity { didSet { updatePinned() } }
    @ObservationIgnored var pinnedPillsTop: CGFloat = 0 { didSet { updatePinned() } }
    /// The filters have scrolled up to the top and stay pinned there.
    private(set) var pinned = false

    private func updatePinned() {
        let now = WalletHeader.isPinned(pillsTop: pillsTop, pinnedPillsTop: pinnedPillsTop)
        if now != pinned { pinned = now }   // only a real change reaches the screen
    }
}

/// The pinned filter bar, shown once the filters reach the top. Reads only `pinned`, so it changes
/// when the filters pin or unpin, not on every scroll frame.
private struct PinnedOverlay<Bar: View>: View {
    let scroll: WalletScroll
    let enabled: Bool
    @ViewBuilder let bar: () -> Bar

    var body: some View {
        let pinned = enabled && scroll.pinned
        Group {
            if pinned { bar().transition(.opacity) } else { bar().hidden() }
        }
        .animation(.easeOut(duration: 0.15), value: pinned)
    }
}

/// The nature scene, held still and blurred as the Wallet scrolls up (like the system's blur under
/// the status bar), and clear and moving again back at the top.
private struct NatureBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    let scroll: WalletScroll
    let animated: Bool
    let hasStack: Bool

    var body: some View {
        let scrolled = scroll.offset > 2
        let frost = min(1, max(0, scroll.offset) / 120)
        NatureHeroBackground(animated: animated && !scrolled, fallFloor: hasStack ? scroll.stackTop : nil)
            .blur(radius: 14 * frost)
            // Frosted, like the system's blur: washed toward the page colour as well as softer, so
            // text over it stays easy to read (lighter by day, darker at night).
            .overlay { (colorScheme == .dark ? Color.black : Color.white).opacity(0.35 * frost).ignoresSafeArea() }
    }
}

/// Keeps the add button beside the summary: `inset` down from the top, moving with the page as it
/// scrolls (off the top, or down with a pull to refresh) while `follows` is on.
private struct RidesWithScroll: ViewModifier {
    let scroll: WalletScroll
    let inset: CGFloat
    let follows: Bool

    func body(content: Content) -> some View {
        content.padding(.top, inset).offset(y: follows ? -scroll.offset : 0)
    }
}

private extension View {
    /// While a card is open, the rest of the Wallet travels off screen (the blur is applied once,
    /// over the whole scroll view). With Reduce Motion it fades in place instead.
    func away(_ away: Bool, drift: CGFloat, fades: Bool) -> some View {
        offset(y: away ? drift : 0).opacity(away && fades ? 0 : 1)
    }
}


