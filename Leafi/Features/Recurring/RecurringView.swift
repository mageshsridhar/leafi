import SwiftUI

/// Bills, subscriptions and income (R-1 to R-7).
struct RecurringView: View {
    @Environment(AppModel.self) private var app
    enum Segment: String, CaseIterable { case upcoming = "Upcoming", subscriptions = "Subscriptions", income = "Income" }
    @State private var segment: Segment = .upcoming
    @State private var showingCanceled = false
    @State private var selectedStreamID: String?

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let streams = app.cachedRecurringStreams()
        let cardsByID = Dictionary(uniqueKeysWithValues: app.cachedCardsList().map { ($0.id, $0) })
        List {
            Section {
            } header: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("About \(Text(MoneyFormat.amount(Recurring.monthlyTotal(streams), cents: false)).fontWeight(.semibold).foregroundStyle(.primary)) a month in bills & subscriptions")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                    Picker("View", selection: $segment) { ForEach(Segment.allCases, id: \.self) { Text($0.rawValue) } }
                        .pickerStyle(.segmented).padding(.top, 8)
                }
                .textCase(nil)
                .padding(.horizontal, -16)
            }
            switch segment {
            case .upcoming: upcoming(streams, cardsByID: cardsByID, today: today)
            case .subscriptions: subscriptions(streams, cardsByID: cardsByID)
            case .income: income(streams, cardsByID: cardsByID)
            }
            canceledSection(streams, cardsByID: cardsByID)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Recurring")
        .task { await app.refreshRecurringIfStale() }
        .sheet(isPresented: Binding(get: { selectedStreamID != nil }, set: { if !$0 { selectedStreamID = nil } })) {
            if let id = selectedStreamID, let stream = streams.first(where: { $0.id == id }) {
                RecurringDetailSheet(stream: stream, card: cardsByID[stream.accountID], today: today)
                    .presentationDetents([.fraction(0.70), .large])
            }
        }
    }

    // R-3
    @ViewBuilder private func upcoming(_ streams: [RecurringStream], cardsByID: [String: Card], today: LocalDate) -> some View {
        let groups = Upcoming.groups(streams, today: today)
        if groups.isEmpty { Section { Text("No upcoming bills.").foregroundStyle(Theme.secondaryText) } }
        ForEach(Array(groups.enumerated()), id: \.element.title) { index, group in
            Section(group.title) {
                ForEach(Array(group.streams.enumerated()), id: \.element.id) { i, s in
                    Button { selectedStreamID = s.id } label: {
                        StreamRow(stream: s, card: cardsByID[s.accountID], date: s.predictedNextDate,
                                  highlight: index == 0 && i == 0, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .swipeActions { cancelButton(s) }
                }
            }
        }
    }

    // R-4, R-6
    @ViewBuilder private func subscriptions(_ streams: [RecurringStream], cardsByID: [String: Card]) -> some View {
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
                        StreamRow(stream: s, card: cardsByID[s.accountID], date: nil)
                        Button("Track") { edit { try app.ledger.setStreamTracked(true, for: s.id) } }.buttonStyle(.borderless).tint(Theme.accent)
                        Button("Dismiss") { edit { try app.ledger.setStreamCanceled(true, for: s.id) } }.buttonStyle(.borderless).tint(Theme.secondaryText)
                    }
                }
            }
        }
        Section {
            ForEach(streams.filter { $0.isActiveOutflow && $0.kind == .subscription }.sorted { $0.monthlyAmount > $1.monthlyAmount }) { s in
                Button { selectedStreamID = s.id } label: {
                    StreamRow(stream: s, card: cardsByID[s.accountID], date: nil, showsChevron: true)
                }
                .buttonStyle(.plain)
                .swipeActions { cancelButton(s); kindButton(s) }
            }
        }
    }

    // R-5
    @ViewBuilder private func income(_ streams: [RecurringStream], cardsByID: [String: Card]) -> some View {
        let inflows = streams.filter { $0.direction == .inflow && !$0.isHidden && $0.status != .tombstoned }
        Section {
            if inflows.isEmpty { Text("No regular income found.").foregroundStyle(Theme.secondaryText) }
            ForEach(inflows) { s in
                Button { selectedStreamID = s.id } label: {
                    StreamRow(stream: s, card: cardsByID[s.accountID], date: s.predictedNextDate, showsChevron: true)
                }
                .buttonStyle(.plain)
                .swipeActions { cancelButton(s) }
            }
        }
    }

    // R-7
    @ViewBuilder private func canceledSection(_ streams: [RecurringStream], cardsByID: [String: Card]) -> some View {
        let canceled = streams.filter { $0.isHidden }
        let savedMonthly = Recurring.canceledMonthlySavings(streams)
        if !canceled.isEmpty {
            Section {
                DisclosureGroup(isExpanded: $showingCanceled) {
                    ForEach(canceled) { s in
                        Button { selectedStreamID = s.id } label: {
                            StreamRow(stream: s, card: cardsByID[s.accountID], date: nil, showsChevron: true)
                                .opacity(0.65)
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Resume") { edit { try app.ledger.setStreamCanceled(false, for: s.id) } }
                                .tint(Theme.positive)
                            if s.isManual {
                                Button("Delete", role: .destructive) { edit { try app.ledger.deleteManualRecurring(s.id) } }
                            }
                        }
                    }
                } label: {
                    HStack {
                        Text("Canceled (\(canceled.count))")
                        Spacer()
                        if savedMonthly > 0 {
                            Text("Saving \(MoneyFormat.amount(savedMonthly, cents: false))/mo")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Theme.positive)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    private func cancelButton(_ s: RecurringStream) -> some View {
        Button("Cancel", role: .destructive) {
            edit { try app.ledger.setStreamCanceled(true, for: s.id) }
        }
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

/// Detail & management sheet for a recurring payment: switch Bill/Subscription, cancel so it stops
/// counting toward recurring totals and upcoming bills, or resume/delete it later.
private struct RecurringDetailSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let stream: RecurringStream
    let card: Card?
    let today: LocalDate
    @State private var confirmingCancel = false
    @State private var confirmingDelete = false

    private var kindNoun: String {
        if stream.direction == .inflow { return "recurring income" }
        return stream.kind == .subscription ? "subscription" : "recurring payment"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        MerchantLogo(name: stream.merchantName, logoURL: stream.logoURL, category: stream.category,
                                     size: 46, cardColorHex: card?.colorHex)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(stream.merchantName).font(.headline)
                                if stream.isHidden {
                                    Text("Canceled")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Theme.secondaryText)
                                        .padding(.horizontal, 7).padding(.vertical, 2)
                                        .background(Theme.track, in: Capsule())
                                }
                            }
                            Text("\(MoneyFormat.amount(abs(stream.lastAmount))) · \(stream.frequency.label)")
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondaryText)
                                .monospacedDigit()
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)

                    if let card {
                        LabeledContent("Card") {
                            HStack(spacing: 6) {
                                MiniCardBadge(colorHex: card.colorHex, width: 22)
                                Text(card.mask.map { "\(card.name) •• \($0)" } ?? card.name)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                        }
                    }

                    if !stream.isHidden, let next = stream.predictedNextDate {
                        LabeledContent("Next expected", value: ManualForm.formattedDate(next, relativeTo: today))
                    }

                    if let hike = stream.priceIncrease {
                        LabeledContent("Price change") {
                            Text("↑ \(MoneyFormat.amount(hike)) more")
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.negative)
                                .monospacedDigit()
                        }
                    }

                    if stream.direction == .outflow {
                        Picker("Type", selection: Binding(
                            get: { stream.kind },
                            set: { newKind in
                                try? app.ledger.setStreamKind(newKind, for: stream.id)
                                app.didEdit()
                            }
                        )) {
                            Text("Subscription").tag(RecurringKind.subscription)
                            Text("Bill").tag(RecurringKind.bill)
                        }
                    }
                }

                Section {
                    if stream.isHidden {
                        Button {
                            try? app.ledger.setStreamCanceled(false, for: stream.id, today: today)
                            app.didEdit()
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            dismiss()
                        } label: {
                            Text("Resume \(kindNoun)")
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.positive)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        Button(role: .destructive) {
                            confirmingCancel = true
                        } label: {
                            Text("Cancel \(kindNoun)")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                        }
                    }

                    if stream.isManual {
                        Button("Delete permanently", role: .destructive) {
                            confirmingDelete = true
                        }
                        .frame(maxWidth: .infinity)
                    }
                } footer: {
                    if stream.isHidden {
                        Text("Canceled payments don't count toward your monthly totals or upcoming bills.")
                    } else if stream.isManual {
                        Text("Canceling stops automatic future charges and removes it from your monthly totals. Past transactions stay untouched.")
                    } else {
                        Text("Canceling removes it from your monthly totals and upcoming bills. It doesn't cancel the service with \(stream.merchantName).")
                    }
                }
            }
            .navigationTitle(stream.direction == .inflow ? "Recurring income" : "Recurring payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Cancel \(stream.merchantName)?", isPresented: $confirmingCancel) {
                Button("Cancel \(kindNoun)", role: .destructive) {
                    try? app.ledger.setStreamCanceled(true, for: stream.id, today: today)
                    app.didEdit()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                    dismiss()
                }
                Button("Keep active", role: .cancel) {}
            } message: {
                Text(stream.isManual
                     ? "Future charges won't be posted automatically and it won't count toward your recurring totals. You can resume it anytime under Canceled."
                     : "It will stop counting toward your monthly recurring totals and upcoming bills. You can resume it anytime under Canceled.")
            }
            .alert("Delete \(stream.merchantName)?", isPresented: $confirmingDelete) {
                Button("Delete", role: .destructive) {
                    try? app.ledger.deleteManualRecurring(stream.id)
                    app.didEdit()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes the recurring schedule. Past logged expenses stay on your card.")
            }
        }
    }
}

/// One recurring payment: optional date column, merchant logo with card badge, frequency or price note, amount.
struct StreamRow: View {
    let stream: RecurringStream
    let card: Card?
    let date: LocalDate?
    var highlight = false
    var showsChevron = false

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
                    Text("↑ \(MoneyFormat.amount(increase)) more").font(.footnote.weight(.semibold)).foregroundStyle(Theme.negative)
                } else {
                    Text(stream.frequency.label).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
            }
            Spacer()
            Text(MoneyFormat.amount(stream.lastAmount < 0 ? -stream.lastAmount : stream.lastAmount))
                .font(.subheadline.weight(.medium)).monospacedDigit()
                .foregroundStyle(stream.direction == .inflow ? Theme.positive : .primary)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.secondaryText.opacity(0.6))
            }
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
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
