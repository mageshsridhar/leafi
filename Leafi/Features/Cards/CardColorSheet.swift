import SwiftUI

/// Naming a card: what it shows while being renamed. Clearing the name goes back to the original
/// (the bank's name, or what a manual card was called when added).
enum CardNaming {
    /// Long enough for any real nickname, short enough to fit on the card face.
    static let limit = 40

    static func preview(typed: String, original: String) -> String {
        let name = String(typed.trimmingCharacters(in: .whitespacesAndNewlines).prefix(limit))
        return name.isEmpty ? original : name
    }
}

/// Card name, color (presets or any color) and removal (CL-1, CL-2).
struct CardColorSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let card: Card
    let bankColor: String?
    @State private var nickname = ""
    @State private var initialNickname = ""
    @State private var originalName = ""
    @State private var selectedColorHex = ""
    @State private var initialColorHex = ""
    @State private var loaded = false
    @State private var removed = false
    @State private var confirmingRemove = false
    @State private var showingImport = false
    var onRemoved: () -> Void = {}

    var body: some View {
        let resolvedOriginal = originalName.isEmpty ? card.name : originalName
        let resolvedColor = selectedColorHex.isEmpty ? card.colorHex : selectedColorHex
        var preview = card
        let _ = {
            preview.name = CardNaming.preview(typed: nickname, original: resolvedOriginal)
            preview.colorHex = resolvedColor
        }()
        NavigationStack {
            Form {
                Section {
                    CardFace(card: preview, bankLogo: nil, spent: 0, monthName: "", showsSpending: false)
                        .frame(width: 220)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                // Up top, so it's on screen even when the sheet opens at half height.
                Section {
                    TextField(resolvedOriginal, text: $nickname)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .onSubmit { commitChanges() }
                        .onChange(of: nickname) { _, new in if new.count > CardNaming.limit { nickname = String(new.prefix(CardNaming.limit)) } }
                } header: {
                    Text("Name")
                } footer: {
                    Text("Leave it empty to use \(resolvedOriginal).")
                }
                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(CardColorChoices.options(bankColor: bankColor), id: \.self) { hex in
                                Button { selectedColorHex = hex } label: {
                                    Circle().fill(Color(hex: hex)).frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(.black.opacity(CardStyle(hex: hex).needsOutline ? 0.2 : 0), lineWidth: 0.5))
                                        .padding(3)
                                        .overlay(Circle().strokeBorder(hex.caseInsensitiveCompare(resolvedColor) == .orderedSame ? Theme.accent : .clear, lineWidth: 2.5))
                                }
                                .accessibilityLabel(hex == bankColor ? "Bank color" : "Color \(hex)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    // Buffer live ColorPicker drags in local @State; persist once on Done/dismiss
                    // instead of writing to SQLite + bumping app.revision at 60–120 Hz.
                    ColorPicker("Custom color", selection: Binding(get: { Color(hex: resolvedColor) },
                                                                   set: { selectedColorHex = HexColor.hexString(from: $0) }),
                                supportsOpacity: false)
                }
                Section {
                    Button {
                        showingImport = true
                    } label: {
                        Label("Import transactions (CSV)", systemImage: "square.and.arrow.down")
                    }
                } footer: {
                    Text("Import past transactions from a bank CSV onto this card. Duplicates are skipped automatically and bank sync won't overwrite them.")
                }
                Section {
                    Button("Remove card", role: .destructive) { confirmingRemove = true }
                }
            }
            .navigationTitle("Card").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Done") {
                    commitChanges()
                    dismiss()
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                let current = app.cachedCardsList().first { $0.id == card.id } ?? card
                let original = (try? app.ledger.originalName(for: card.id)) ?? current.name
                originalName = original
                let initialNick = current.name == original ? "" : current.name
                nickname = initialNick
                initialNickname = initialNick
                selectedColorHex = current.colorHex
                initialColorHex = current.colorHex
            }
            // Swiping the sheet away keeps edits too.
            .onDisappear { commitChanges() }
            .sheet(isPresented: $showingImport) {
                ImportTransactionsSheet(card: card)
            }
            .background {
                // Alert buttons take their color from the presenting view: keep Cancel neutral (destructive stays red).
                Color.clear
                    .alert("Remove \(preview.name)?", isPresented: $confirmingRemove) {
                        Button("Remove card", role: .destructive) { Task { await remove() } }
                        Button("Cancel", role: .cancel) {}
                    } message: { Text(removeMessage) }
                    .tint(.primary)
            }
        }
    }

    private func commitChanges() {
        guard loaded, !removed else { return }
        let nickChanged = nickname != initialNickname
        let colorChanged = selectedColorHex.caseInsensitiveCompare(initialColorHex) != .orderedSame
        guard nickChanged || colorChanged else { return }
        // After "Remove card" the sheet closes too: don't bring back settings for a card that's gone.
        guard (try? app.ledger.originalName(for: card.id)) != nil else { return }
        if nickChanged {
            try? app.ledger.setNickname(nickname, for: card.id)
            initialNickname = nickname
        }
        if colorChanged {
            try? app.ledger.setCardColor(selectedColorHex == bankColor ? nil : selectedColorHex, for: card.id)
            initialColorHex = selectedColorHex
        }
        app.didEdit()
    }

    private var removeMessage: String {
        if card.isManual { return "Its expenses are deleted too. This can't be undone." }
        let others = (try? BankRemoval.cardNames(sharingItemWith: card.id, in: app.context)) ?? []
        let also = others.isEmpty ? "" : " \(others.joined(separator: ", ")) from the same bank will be removed too."
        return "Its transactions leave Leafi.\(also) Plaid doesn't give the connection slot back."
    }

    private func remove() async {
        removed = true
        if card.isManual {
            try? app.ledger.removeManualCard(card.id)
        } else {
            guard let plaid = await app.plaidClient() else { removed = false; return }
            try? await BankRemoval(context: app.context, plaid: plaid, secrets: app.secrets).remove(itemID: card.itemID)
        }
        app.didEdit()
        dismiss()
        onRemoved()
    }
}
