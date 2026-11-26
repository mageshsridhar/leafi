import SwiftUI

/// Adds an expense by hand to any card, manual or linked.
struct AddExpenseSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let cards: [Card]
    @State private var amountText = ""
    @State private var merchant = ""
    @State private var category: CategoryID = .foodAndDrink
    @State private var cardID: String?
    @State private var date = Date.now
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
                    Picker("Card", selection: $cardID) {
                        Text("Choose").tag(String?.none)
                        ForEach(cards) { card in Text(card.mask.map { "\(card.name) •• \($0)" } ?? card.name).tag(String?.some(card.id)) }
                    }
                    Picker("Category", selection: $category) {
                        ForEach(ManualForm.categories, id: \.self) { Text($0.displayName).tag($0) }
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                }
            }
            .navigationTitle("Add expense").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        guard let cardID, let amount = NewBudgetForm.amount(from: amountText) else { return }
                        try? app.ledger.addManualTransaction(cardID: cardID, amount: amount, merchant: merchant, category: category,
                                                              date: LocalDate(date, calendar: .current))
                        app.didEdit()
                        // Felt as the sheet goes, so it confirms the save rather than the dismissal.
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        dismiss()
                    }
                    .disabled(!ManualForm.canSaveExpense(amountText: amountText, merchant: merchant, cardID: cardID))
                }
            }
            .onAppear {
                if cardID == nil { cardID = cards.first(where: \.isManual)?.id ?? cards.first?.id }
                amountFocused = true
            }
        }
    }
}
