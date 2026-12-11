import SwiftUI

/// One budget: this month, last 6 months, leftover setting, transactions, edit (BD-1 to BD-5).
struct BudgetDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let category: CategoryID
    let month: MonthKey
    @State private var editing = false

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let data = app.snapshot()
        let plans = app.cachedBudgetPlans()
        let book = app.budgetBook(today: today)
        if let status = book.status(for: category, in: month), let plan = plans.first(where: { $0.category == category }) {
            let cardsByID = Dictionary(uniqueKeysWithValues: data.cards.map { ($0.id, $0) })
            BannerScreen(health: status.health, bannerHeight: 330) {
                header(status)
            } content: {
                chart(book.history(for: category, endingIn: month, months: 6)).padding(.top, 20)
                SectionHeader(title: "Leftover money")
                Picker("Leftover money", selection: Binding(get: { plan.mode(in: today.monthKey) },
                                                            set: { mode in edit { try app.ledger.updateBudget(category, mode: mode, from: today.monthKey) } })) {
                    ForEach(RolloverMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                let list = data.transactions
                    .filter { $0.category == category && $0.effectiveDate.monthKey == month && !$0.isExcludedFromBudgets }
                    .sorted { $0.date > $1.date }
                SectionHeader(title: "Transactions")
                if list.isEmpty {
                    Text("Nothing spent yet.").foregroundStyle(Theme.secondaryText).frame(maxWidth: .infinity).padding(.vertical, 20)
                } else {
                    let firstID = list.first?.id
                    LazyVStack(spacing: 0) {
                        ForEach(list) { t in
                            if t.id != firstID { Divider().overlay(Theme.separator) }
                            NavigationLink(value: t) { TransactionRow(transaction: t, card: cardsByID[t.accountID]) }.buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                }
            }
            .toolbar {
                Button("Edit") { editing = true }.tint(.white)
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .sheet(isPresented: $editing) {
                EditBudgetSheet(category: category, currentAmount: plan.amount(in: today.monthKey), month: today.monthKey) { dismiss() }
                    .presentationDetents([.medium])
            }
        } else {
            ContentUnavailableView("No budget", systemImage: "chart.pie")
        }
    }

    private func header(_ s: BudgetStatus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(category.displayName) · \(month.name)").font(.subheadline).opacity(0.85).padding(.top, 4)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                RollingAmount(value: s.left < 0 ? -s.left : s.left, font: .system(size: 60, weight: .semibold))
                Text(s.left < 0 ? "over" : "left").font(.headline).opacity(0.85)
            }
            Text(BudgetDetailText.amountLine(s)).font(.footnote).opacity(0.85).monospacedDigit()
            ProgressBar(fraction: Progress.fraction(spent: s.spent, of: s.available), pace: Progress.fraction(spent: s.pace, of: s.available),
                        color: .white, track: .white.opacity(0.28), tick: .black.opacity(0.55), height: 8)
                .padding(.top, 8)
            GlassPill(text: "● \(s.health.label.prefix(1).uppercased() + s.health.label.dropFirst()) · pace for today is \(MoneyFormat.amount(s.pace, cents: false))").padding(.top, 8)
        }
    }

    private func chart(_ history: [BudgetStatus]) -> some View {
        let color = Theme.color(for: category)
        return WidgetTile(title: "Last 6 months") {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(HistoryBar.bars(from: history)) { bar in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 5).fill(Theme.track).frame(height: 72 * bar.availableHeight)
                            RoundedRectangle(cornerRadius: 5).fill(bar.isOver ? Theme.negative : color).frame(height: 72 * bar.spentHeight)
                        }
                        .frame(height: 72, alignment: .bottom)
                        Text(bar.label).font(.caption2).foregroundStyle(Theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 12) {
                Label("available", systemImage: "square.fill").foregroundStyle(Theme.track)
                Label("spent", systemImage: "square.fill").foregroundStyle(color)
            }
            .font(.caption2).labelStyle(.titleAndIcon)
        }
    }

    private func edit(_ change: () throws -> Void) {
        try? change()
        app.didEdit()
    }
}

/// BD-5: change the monthly amount from this month on, or delete the budget.
struct EditBudgetSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let category: CategoryID
    let currentAmount: Decimal
    let month: MonthKey
    let onDelete: () -> Void
    @State private var amountText = ""
    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Monthly amount", text: $amountText).keyboardType(.decimalPad)
                } footer: { Text("Takes effect from \(month.name). Earlier months keep their amount.") }
                Section {
                    Button("Delete budget", role: .destructive) { confirmingDelete = true }
                }
            }
            .navigationTitle(category.displayName).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let amount = NewBudgetForm.amount(from: amountText) else { return }
                        try? app.ledger.updateBudget(category, amount: amount, from: month)
                        app.didEdit()
                        dismiss()
                    }
                    .disabled(NewBudgetForm.amount(from: amountText) == nil)
                }
            }
            .background {
                // Alert buttons take their color from the presenting view: keep Cancel neutral (destructive stays red).
                Color.clear
                    .alert("Delete the \(category.displayName) budget?", isPresented: $confirmingDelete) {
                Button("Delete budget", role: .destructive) {
                    try? app.ledger.deleteBudget(category)
                    app.didEdit()
                    dismiss()
                    onDelete()
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Its history and rollover go too. Transactions aren't affected.") }
                    .tint(.primary)
            }
            .onAppear { amountText = NSDecimalNumber(decimal: currentAmount).stringValue }
        }
    }
}
