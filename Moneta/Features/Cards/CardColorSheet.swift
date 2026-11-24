import SwiftUI

/// Card color, nickname and budget setting (CL-1 to CL-3).
struct CardColorSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let card: Card
    let bankColor: String?
    @State private var nickname = ""
    @State private var confirmingRemove = false
    var onRemoved: () -> Void = {}

    var body: some View {
        let _ = app.revision
        let current = (try? app.ledger.cards())?.first { $0.id == card.id } ?? card
        NavigationStack {
            Form {
                Section {
                    CardFace(card: current, bankLogo: nil, spent: 0, monthName: "", showsSpending: false)
                        .scaleEffect(0.62)
                        .frame(height: CardFace.height * 0.62)
                        .frame(maxWidth: .infinity)
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(CardColorChoices.options(bankColor: bankColor), id: \.self) { hex in
                                Button { setColor(hex) } label: {
                                    Circle().fill(Color(hex: hex)).frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(.black.opacity(CardStyle(hex: hex).needsOutline ? 0.2 : 0), lineWidth: 0.5))
                                        .padding(3)
                                        .overlay(Circle().strokeBorder(hex.caseInsensitiveCompare(current.colorHex) == .orderedSame ? Theme.accent : .clear, lineWidth: 2.5))
                                }
                                .accessibilityLabel(hex == bankColor ? "Bank color" : "Color \(hex)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section {
                    TextField("Nickname", text: $nickname).onSubmit { save { try app.ledger.setNickname(nickname, for: card.id) } }
                    Toggle("Count toward budgets", isOn: Binding(get: { current.countsTowardBudgets },
                                                               set: { value in save { try app.ledger.setCountsTowardBudgets(value, for: card.id) } }))
                        .tint(Theme.positive)
                } footer: {
                    Text("When off, this card's spending still shows in Wallet but isn't counted in budgets.")
                }
                Section {
                    Button("Remove card", role: .destructive) { confirmingRemove = true }
                }
            }
            .navigationTitle("Card").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") {
                    save { try app.ledger.setNickname(nickname, for: card.id) }
                    dismiss()
                }
            }
            .onAppear { nickname = current.name }
            .background {
                // Alert buttons take their color from the presenting view: keep Cancel neutral (destructive stays red).
                Color.clear
                    .alert("Remove \(current.name)?", isPresented: $confirmingRemove) {
                        Button("Remove card", role: .destructive) { Task { await remove() } }
                        Button("Cancel", role: .cancel) {}
                    } message: { Text(removeMessage) }
                    .tint(.primary)
            }
        }
    }

    /// PL-8 warning, including other cards from the same bank login.
    private var removeMessage: String {
        let others = (try? BankRemoval.cardNames(sharingItemWith: card.id, in: app.context)) ?? []
        let also = others.isEmpty ? "" : " \(others.joined(separator: ", ")) from the same bank will be removed too."
        return "Its transactions leave Moneta.\(also) Plaid doesn't give the connection slot back."
    }

    private func remove() async {
        guard let plaid = await app.plaidClient() else { return }
        try? await BankRemoval(context: app.context, plaid: plaid, secrets: app.secrets).remove(itemID: card.itemID)
        app.didEdit()
        dismiss()
        onRemoved()
    }

    private func setColor(_ hex: String) {
        // Choosing the bank color clears the override so the card follows the bank again.
        save { try app.ledger.setCardColor(hex == bankColor ? nil : hex, for: card.id) }
    }

    private func save(_ change: () throws -> Void) {
        try? change()
        app.didEdit()
    }
}
