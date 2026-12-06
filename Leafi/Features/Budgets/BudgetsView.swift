import SwiftUI

/// Budgets tab (BU-1 to BU-5).
struct BudgetsView: View {
    @Environment(AppModel.self) private var app
    @State private var month = LocalDate(.now, calendar: .current).monthKey
    @State private var addingBudget = false

    var body: some View {
        let _ = app.revision
        let today = LocalDate(.now, calendar: .current)
        let cards = (try? app.ledger.cards()) ?? []
        let plans = (try? app.ledger.budgetPlans()) ?? []
        let book = BudgetBook(plans: plans, transactions: (try? app.ledger.transactions()) ?? [],
                              excludedAccounts: Set(cards.filter { !$0.countsTowardBudgets }.map(\.id)), today: today)
        let statuses = book.statuses(in: month).sorted { $0.category.displayName < $1.category.displayName }
        let totals = BudgetCalculator.overall(statuses)
        let loading = app.isFirstLoad && plans.isEmpty
        NavigationStack {
            BannerScreen(health: totals.health) {
                header(totals, statuses: statuses, today: today, earliest: plans.map(\.startMonth).min() ?? month).skeleton(loading)
            } content: {
                if statuses.isEmpty && !loading {
                    VStack(spacing: 10) {
                        Text("No budgets for \(month.name)").font(.headline)
                        Text("Set a monthly amount for a category to track it here.").font(.subheadline).foregroundStyle(Theme.secondaryText)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                } else {
                    RowGroup {
                        ForEach(statuses, id: \.category) { s in
                            NavigationLink(value: s.category) { BudgetRow(status: s) }.buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 20)
                    .skeleton(loading)
                }
                if month == today.monthKey {
                    Button { addingBudget = true } label: { Label("New budget", systemImage: "plus").frame(maxWidth: .infinity) }
                        .font(.body.weight(.medium)).tint(Theme.accent).padding(.top, 14)
                }
            }
            .refreshable { await app.refresh() }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: CategoryID.self) { category in BudgetDetailView(category: category, month: month) }
            .navigationDestination(for: CardTransaction.self) { t in TransactionDetailView(transactionID: t.id) }
            .sheet(isPresented: $addingBudget) {
                NewBudgetSheet(existing: Set(plans.map(\.category)), month: today.monthKey).presentationDetents([.medium])
            }
        }
    }

    private func header(_ totals: BudgetTotals, statuses: [BudgetStatus], today: LocalDate, earliest: MonthKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Budgets").font(.largeTitle.bold())
                Spacer()
                HStack(spacing: 0) {
                    Button { month = month.previous } label: { Image(systemName: "chevron.left").frame(width: TouchTarget.minimum, height: TouchTarget.minimum).contentShape(Rectangle()) }
                        .disabled(!MonthSwitcher.canGoBack(from: month, earliest: earliest)).accessibilityLabel("Previous month")
                    Text(month.shortName).font(.subheadline.weight(.medium))
                    Button { month = month.next } label: { Image(systemName: "chevron.right").frame(width: TouchTarget.minimum, height: TouchTarget.minimum).contentShape(Rectangle()) }
                        .disabled(!MonthSwitcher.canGoForward(from: month, current: today.monthKey)).accessibilityLabel("Next month")
                }
                .tint(.white)
            }
            .padding(.top, 8)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    RollingAmount(value: totals.left, font: .system(size: 52, weight: .semibold)).fixedSize()
                    Text("left of \(MoneyFormat.amount(totals.available, cents: false))").font(.headline).opacity(0.85).fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    RollingAmount(value: totals.left, font: .system(size: 52, weight: .semibold))
                    Text("left of \(MoneyFormat.amount(totals.available, cents: false))").font(.headline).opacity(0.85)
                }
            }
            .padding(.top, 10)
            SegmentedBar(segments: statuses.map { .init(color: .white.opacity(0.92), weight: max(0, NSDecimalNumber(decimal: $0.spent).doubleValue)) }
                         + [.init(color: .white.opacity(0.28), weight: max(0, NSDecimalNumber(decimal: totals.left).doubleValue))])
                .padding(.top, 8)
            if let chip = RolloverChip.text(for: totals.carriedIn) {
                GlassPill(text: "\(chip) rolled in from \(month.previous.name)").padding(.top, 8)
            }
        }
    }
}

/// One category row: icon, name, rollover chip, spent of available, left, bar with pace tick (BU-3).
struct BudgetRow: View {
    let status: BudgetStatus

    var body: some View {
        let color = Theme.color(for: status.category)
        let over = status.left < 0
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: status.category.symbol).font(.subheadline.weight(.semibold)).foregroundStyle(color)
                    .frame(width: 36, height: 36).background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(status.category.displayName).font(.body.weight(.semibold))
                        if let chip = RolloverChip.text(for: status.carriedIn) {
                            Text(chip).font(.caption2.weight(.medium)).padding(.horizontal, 7).padding(.vertical, 2)
                                .foregroundStyle(status.carriedIn > 0 ? Theme.positive : Theme.negative)
                                .background((status.carriedIn > 0 ? Theme.positive : Theme.negative).opacity(0.15), in: Capsule())
                        }
                    }
                    Text("\(MoneyFormat.amount(status.spent, cents: false)) of \(MoneyFormat.amount(status.available, cents: false))")
                        .font(.footnote).foregroundStyle(Theme.secondaryText).monospacedDigit()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(MoneyFormat.amount(status.left, cents: false)).font(.body.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(over ? Theme.negative : .primary)
                    Text(over ? "over" : "left").font(.caption2).foregroundStyle(Theme.secondaryText)
                }
            }
            ProgressBar(fraction: Progress.fraction(spent: status.spent, of: status.available),
                        pace: Progress.fraction(spent: status.pace, of: status.available),
                        color: over ? Theme.negative : color, tick: .primary)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// BU-4: pick a category, a monthly amount and a rollover mode.
struct NewBudgetSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let existing: Set<CategoryID>
    let month: MonthKey
    @State private var category: CategoryID?
    @State private var amountText = ""
    @State private var mode: RolloverMode = .rollOverAll

    var body: some View {
        let options = NewBudgetForm.availableCategories(existing: existing)
        NavigationStack {
            Form {
                Picker("Category", selection: $category) {
                    Text("Choose").tag(CategoryID?.none)
                    ForEach(options, id: \.self) { Text($0.displayName).tag(CategoryID?.some($0)) }
                }
                TextField("Monthly amount", text: $amountText).keyboardType(.decimalPad)
                Picker("Leftover money", selection: $mode) {
                    ForEach(RolloverMode.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .navigationTitle("New budget").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let category, let amount = NewBudgetForm.amount(from: amountText) else { return }
                        try? app.ledger.createBudget(category, amount: amount, mode: mode, startingIn: month)
                        app.didEdit()
                        dismiss()
                    }
                    .disabled(category == nil || NewBudgetForm.amount(from: amountText) == nil)
                }
            }
        }
    }
}
