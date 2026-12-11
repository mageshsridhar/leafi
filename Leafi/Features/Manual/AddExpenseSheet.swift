import SwiftUI

/// Adds an expense by hand to a manual card.
struct AddExpenseSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let card: Card
    @State private var amountText = ""
    @State private var merchant = ""
    @State private var category: CategoryID = .foodAndDrink
    @State private var date = Date.now
    @State private var isRecurring = false
    @State private var frequency: RecurringFrequency = .monthly
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("$").font(.title.bold()).foregroundStyle(Theme.secondaryText)
                        TextField("0.00", text: $amountText).font(.title.bold()).keyboardType(.decimalPad).focused($amountFocused)
                    }
                    TextField("Where, e.g. Farmers Market", text: $merchant)
                }
                Section {
                    LabeledContent("Card") {
                        HStack(spacing: 8) {
                            MiniCardBadge(colorHex: card.colorHex, width: 24)
                            Text(card.mask.map { "\(card.name) •• \($0)" } ?? card.name)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    Picker("Category", selection: $category) {
                        ForEach(ManualForm.categories, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                }
                Section {
                    Toggle("Recurring", isOn: $isRecurring.animation(.snappy))
                        .tint(Theme.accent)
                    if isRecurring {
                        Picker("Repeats", selection: $frequency) {
                            ForEach(RecurringFrequency.selectable, id: \.self) { freq in
                                Text(freq.label).tag(freq)
                            }
                        }
                    }
                } footer: {
                    if isRecurring {
                        let selected = LocalDate(date, calendar: .current)
                        let today = LocalDate(.now, calendar: .current)
                        let next = frequency.firstDateAfter(max(selected, today), startingFrom: selected)
                        Text("Next payment on \(ManualForm.formattedDate(next, relativeTo: today)).")
                    }
                }
            }
            .navigationTitle("Add expense").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let amount = NewBudgetForm.amount(from: amountText) else { return }
                        _ = try? app.ledger.addManualTransaction(cardID: card.id, amount: amount, merchant: merchant, category: category,
                                                                  date: LocalDate(date, calendar: .current),
                                                                  recurring: isRecurring ? frequency : nil)
                        app.didEdit()
                        // Felt as the sheet goes, so it confirms the save rather than the dismissal.
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        dismiss()
                    }
                    .disabled(!ManualForm.canSaveExpense(amountText: amountText, merchant: merchant, cardID: card.id))
                }
            }
            .onAppear { amountFocused = true }
        }
    }
}
