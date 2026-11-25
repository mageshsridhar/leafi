import SwiftUI

/// One transaction: details and the user's edits (T-1 to T-6).
struct TransactionDetailView: View {
    @Environment(AppModel.self) private var app
    let transactionID: String
    @State private var note = ""
    @State private var confirmingDelete = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var noteFocused: Bool

    var body: some View {
        let _ = app.revision
        if let t = transaction {
            let card = (try? app.ledger.cards())?.first { $0.id == t.accountID }
            let today = LocalDate(.now, calendar: .current)
            ScrollView {
                VStack(spacing: 10) {
                    header(t, card: card, today: today)
                    RowGroup {
                        categoryRow(t)
                        if let card {
                            row("Card") { HStack(spacing: 8) { MiniCardBadge(colorHex: card.colorHex, width: 26); Text("\(card.name) •• \(card.mask ?? "")").foregroundStyle(Theme.secondaryText) } }
                        }
                        if let location { row("Location") { Text(location).foregroundStyle(Theme.secondaryText) } }
                    }
                    if Features.budgets, let impact = impact(t, today: today) { budgetCard(impact, category: t.category) }
                    RowGroup {
                        if Features.budgets {
                            Toggle("Exclude from budgets", isOn: Binding(get: { t.isExcludedFromBudgets }, set: { value in edit { try app.ledger.setExcluded(value, forTransaction: t.id) } }))
                                .padding(.vertical, 6).tint(Theme.positive)
                        }
                        noteRow(t)
                    }
                    if t.isManual {
                        Button("Delete expense", role: .destructive) { confirmingDelete = true }
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                    }
                }
                .padding(Theme.gutter)
            }
            .background(Theme.background)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { note = t.note ?? "" }
            .background {
                Color.clear
                    .alert("Delete this expense?", isPresented: $confirmingDelete) {
                        Button("Delete", role: .destructive) {
                            try? app.ledger.deleteManualTransaction(t.id)
                            app.didEdit()
                            dismiss()
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: { Text("It was added by hand, so it can't come back from the bank.") }
                    .tint(.primary)
            }
        } else {
            ContentUnavailableView("Transaction not found", systemImage: "questionmark")
        }
    }

    private var transaction: CardTransaction? { (try? app.ledger.transactions())?.first { $0.id == transactionID } }

    private var location: String? {
        let id = transactionID
        guard let r = try? app.context.fetch(.init(predicate: #Predicate<TransactionRecord> { $0.transactionID == id })).first else { return nil }
        let parts = [r.city, r.region].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    // T-1
    private func header(_ t: CardTransaction, card: Card?, today: LocalDate) -> some View {
        VStack(spacing: 4) {
            MerchantLogo(name: t.merchantName, logoURL: t.logoURL, category: t.category, size: 64, cardColorHex: card?.colorHex)
            Text(t.merchantName).font(.headline).padding(.top, 10)
            Text(MoneyFormat.transaction(t.amount)).font(.system(size: 44, weight: .bold)).monospacedDigit()
                .foregroundStyle(t.amount < 0 ? Theme.positive : .primary)
            Text(TransactionDetailText.dateLine(date: t.date, today: today, pending: t.isPending))
                .font(.footnote).foregroundStyle(Theme.secondaryText)
        }
        .padding(.vertical, 12)
    }

    // T-2
    private func categoryRow(_ t: CardTransaction) -> some View {
        Menu {
            Picker("Category", selection: Binding(get: { t.category }, set: { c in edit { try app.ledger.setCategory(c, forTransaction: t.id) } })) {
                ForEach(CategoryID.allKnown, id: \.self) { Text($0.displayName).tag($0) }
            }
        } label: {
            row("Category") {
                HStack(spacing: 6) {
                    Circle().fill(Theme.color(for: t.category)).frame(width: 8, height: 8)
                    Text(t.category.displayName).foregroundStyle(.primary)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .tint(.primary)
    }

    // T-4
    private func impact(_ t: CardTransaction, today: LocalDate) -> BudgetImpact? {
        let cards = (try? app.ledger.cards()) ?? []
        let book = BudgetBook(plans: (try? app.ledger.budgetPlans()) ?? [], transactions: (try? app.ledger.transactions()) ?? [],
                              excludedAccounts: Set(cards.filter { !$0.countsTowardBudgets }.map(\.id)), today: today)
        guard !t.isExcludedFromBudgets, let status = book.status(for: t.category, in: t.effectiveDate.monthKey) else { return nil }
        return BudgetImpact(amount: t.amount, status: status)
    }

    private func budgetCard(_ impact: BudgetImpact, category: CategoryID) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) { Circle().fill(Theme.color(for: category)).frame(width: 8, height: 8); Text("\(category.displayName) budget") }
                    .font(.caption.weight(.medium)).foregroundStyle(Theme.secondaryText)
                Spacer()
                Text("\(MoneyFormat.amount(impact.left, cents: false)) \(impact.left < 0 ? "over" : "left")").font(.footnote.weight(.semibold))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(Theme.color(for: category)).frame(width: geo.size.width * impact.spentFraction)
                    Rectangle().fill(.white.opacity(0.5))
                        .mask(Stripes())
                        .frame(width: geo.size.width * min(impact.purchaseFraction, impact.spentFraction))
                        .offset(x: geo.size.width * (impact.spentFraction - min(impact.purchaseFraction, impact.spentFraction)))
                }
            }
            .frame(height: 8).clipShape(Capsule())
            Text("This purchase used \(impact.sharePercent)% of the month's \(category.displayName.lowercased()) budget")
                .font(.caption).foregroundStyle(Theme.secondaryText)
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }

    // T-6
    private func noteRow(_ t: CardTransaction) -> some View {
        HStack {
            Text("Note")
            TextField("Add a note", text: $note, axis: .vertical)
                .multilineTextAlignment(.trailing).foregroundStyle(Theme.secondaryText)
                .focused($noteFocused)
                .onChange(of: note) { _, new in if new.count > Ledger.noteLimit { note = String(new.prefix(Ledger.noteLimit)) } }
                .onSubmit { saveNote(t) }
                .onChange(of: noteFocused) { _, focused in if !focused { saveNote(t) } }
                // Leaving with Back while typing doesn't end editing first, so save on the way out too.
                .onDisappear { saveNote(t) }
        }
        .padding(.vertical, 10)
    }

    private func saveNote(_ t: CardTransaction) {
        guard note != (t.note ?? "") else { return }
        edit { try app.ledger.setNote(note, forTransaction: t.id) }
    }

    private func row<Trailing: View>(_ title: String, @ViewBuilder trailing: () -> Trailing) -> some View {
        HStack { Text(title).foregroundStyle(.primary); Spacer(); trailing() }.padding(.vertical, 11)
    }

    private func edit(_ change: () throws -> Void) {
        try? change()
        app.didEdit()
    }
}

/// Diagonal stripes marking this purchase's share of a bar.
private struct Stripes: View {
    var body: some View {
        Canvas { context, size in
            var x: CGFloat = -size.height
            while x < size.width {
                var p = Path()
                p.move(to: CGPoint(x: x, y: size.height)); p.addLine(to: CGPoint(x: x + size.height, y: 0))
                context.stroke(p, with: .color(.black), lineWidth: 2)
                x += 5
            }
        }
    }
}
