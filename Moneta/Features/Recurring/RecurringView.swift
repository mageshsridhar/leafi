import SwiftUI

/// Bills, subscriptions and income (R-1 to R-7).
struct RecurringView: View {
    @Environment(AppModel.self) private var app
    enum Segment: String, CaseIterable { case upcoming = "Upcoming", subscriptions = "Subscriptions", income = "Income" }
    @State private var segment: Segment = .upcoming
    @State private var showingHidden = false

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let streams = (try? app.ledger.recurringStreams()) ?? []
        let cards = (try? app.ledger.cards()) ?? []
        List {
            Section {
            } header: {
                VStack(alignment: .leading, spacing: 4) {
                    (Text("About ") + Text(MoneyFormat.amount(Recurring.monthlyTotal(streams), cents: false)).fontWeight(.semibold).foregroundColor(.primary)
                        + Text(" a month in bills & subscriptions")).font(.subheadline).foregroundStyle(Theme.secondaryText)
                    Picker("View", selection: $segment) { ForEach(Segment.allCases, id: \.self) { Text($0.rawValue) } }
                        .pickerStyle(.segmented).padding(.top, 8)
                }
                .textCase(nil)
                .padding(.horizontal, -16)
            }
            switch segment {
            case .upcoming: upcoming(streams, cards: cards, today: today)
            case .subscriptions: subscriptions(streams, cards: cards)
            case .income: income(streams, cards: cards)
            }
            hiddenSection(streams, cards: cards)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Recurring")
        .task { await app.refreshRecurringIfStale() }
    }

    // R-3
    @ViewBuilder private func upcoming(_ streams: [RecurringStream], cards: [Card], today: LocalDate) -> some View {
        let groups = Upcoming.groups(streams, today: today)
        if groups.isEmpty { Section { Text("No upcoming bills.").foregroundStyle(Theme.secondaryText) } }
        ForEach(Array(groups.enumerated()), id: \.element.title) { index, group in
            Section(group.title) {
                ForEach(Array(group.streams.enumerated()), id: \.element.id) { i, s in
                    StreamRow(stream: s, card: cards.first { $0.id == s.accountID }, date: s.predictedNextDate, highlight: index == 0 && i == 0)
                        .swipeActions { hideButton(s) }
                }
            }
        }
    }

    // R-4, R-6
    @ViewBuilder private func subscriptions(_ streams: [RecurringStream], cards: [Card]) -> some View {
        let totals = Recurring.subscriptionTotals(streams)
        Section {
        } header: {
            HStack(spacing: 10) {
                WidgetTile(title: "Per month") { Text(MoneyFormat.amount(totals.monthly)).font(.title2.bold()).foregroundStyle(Color(uiColor: .label)).monospacedDigit() }
                WidgetTile(title: "Per year") { Text(MoneyFormat.amount(totals.yearly, cents: false)).font(.title2.bold()).foregroundStyle(Color(uiColor: .label)).monospacedDigit() }
            }
            .textCase(nil)
            .padding(.horizontal, -16)
        }
        let possible = Recurring.possible(streams)
        if !possible.isEmpty {
            Section("Found \(possible.count) possible subscription\(possible.count == 1 ? "" : "s")") {
                ForEach(possible) { s in
                    HStack {
                        StreamRow(stream: s, card: cards.first { $0.id == s.accountID }, date: nil)
                        Button("Track") { edit { try app.ledger.setStreamTracked(true, for: s.id) } }.buttonStyle(.borderless).tint(Theme.accent)
                        Button("Dismiss") { edit { try app.ledger.setStreamHidden(true, for: s.id) } }.buttonStyle(.borderless).tint(Theme.secondaryText)
                    }
                }
            }
        }
        Section {
            ForEach(streams.filter { $0.isActiveOutflow && $0.kind == .subscription }.sorted { $0.monthlyAmount > $1.monthlyAmount }) { s in
                StreamRow(stream: s, card: cards.first { $0.id == s.accountID }, date: nil)
                    .swipeActions { hideButton(s); kindButton(s) }
            }
        }
    }

    // R-5
    @ViewBuilder private func income(_ streams: [RecurringStream], cards: [Card]) -> some View {
        let inflows = streams.filter { $0.direction == .inflow && !$0.isHidden && $0.status != .tombstoned }
        Section {
            if inflows.isEmpty { Text("No regular income found.").foregroundStyle(Theme.secondaryText) }
            ForEach(inflows) { s in
                StreamRow(stream: s, card: cards.first { $0.id == s.accountID }, date: s.predictedNextDate).swipeActions { hideButton(s) }
            }
        }
    }

    // R-7
    @ViewBuilder private func hiddenSection(_ streams: [RecurringStream], cards: [Card]) -> some View {
        let hidden = streams.filter { $0.isHidden }
        if !hidden.isEmpty {
            Section {
                DisclosureGroup("Hidden (\(hidden.count))", isExpanded: $showingHidden) {
                    ForEach(hidden) { s in
                        StreamRow(stream: s, card: cards.first { $0.id == s.accountID }, date: nil)
                            .swipeActions { Button("Show") { edit { try app.ledger.setStreamHidden(false, for: s.id) } }.tint(Theme.positive) }
                    }
                }
            }
        }
    }

    private func hideButton(_ s: RecurringStream) -> some View {
        Button("Hide") { edit { try app.ledger.setStreamHidden(true, for: s.id) } }.tint(Theme.secondaryText)
    }

    private func kindButton(_ s: RecurringStream) -> some View {
        Button(s.kind == .subscription ? "Bill" : "Subscription") {
            edit { try app.ledger.setStreamKind(s.kind == .subscription ? .bill : .subscription, for: s.id) }
        }
        .tint(.indigo)
    }

    private func edit(_ change: () throws -> Void) {
        try? change()
        app.didEdit()
    }
}

/// One recurring payment: optional date column, merchant logo with card badge, frequency or price note, amount.
struct StreamRow: View {
    let stream: RecurringStream
    let card: Card?
    let date: LocalDate?
    var highlight = false

    var body: some View {
        HStack(spacing: 12) {
            if let date {
                let parts = Upcoming.dayParts(date)
                VStack(spacing: 0) {
                    Text(parts.0).font(.caption2.weight(.semibold)).foregroundStyle(highlight ? Theme.accent : Theme.secondaryText)
                    Text(parts.1).font(.subheadline.weight(.bold))
                }
                .frame(width: 32)
            }
            MerchantLogo(name: stream.merchantName, logoURL: stream.logoURL, category: stream.category, cardColorHex: card?.colorHex)
            VStack(alignment: .leading, spacing: 2) {
                Text(stream.merchantName).font(.subheadline.weight(.semibold))
                if let increase = stream.priceIncrease {
                    Text("↑ \(MoneyFormat.amount(increase)) more").font(.footnote.weight(.semibold)).foregroundStyle(.primary)
                } else {
                    Text(stream.frequency.label).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
            }
            Spacer()
            Text(MoneyFormat.amount(stream.lastAmount < 0 ? -stream.lastAmount : stream.lastAmount))
                .font(.subheadline.weight(.medium)).monospacedDigit()
                .foregroundStyle(stream.direction == .inflow ? Theme.positive : .primary)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}

extension RecurringFrequency {
    var label: String {
        switch self {
        case .weekly: "Weekly"
        case .biweekly: "Every 2 weeks"
        case .semiMonthly: "Twice a month"
        case .monthly: "Monthly"
        case .annually: "Yearly"
        case .unknown: "Recurring"
        }
    }
}
