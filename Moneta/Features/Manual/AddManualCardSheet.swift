import SwiftUI

/// Adds a card tracked by hand, with no bank link.
struct AddManualCardSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var lastFour = ""
    @State private var colorHex = CardColor.presets[1]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CardFace(card: Card(id: "preview", itemID: "manual", name: name.isEmpty ? "Card name" : name, bankName: "Manual",
                                        mask: lastFour.isEmpty ? nil : lastFour, colorHex: colorHex, countsTowardBudgets: true,
                                        needsAttention: false, sortOrder: 0, isManual: true),
                             bankLogo: nil, spent: 0, monthName: "", showsSpending: false)
                        .frame(width: 240).frame(maxWidth: .infinity).padding(.vertical, 8)
                        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                Section {
                    TextField("Name, e.g. Cash or Store card", text: $name)
                    TextField("Last 4 digits (optional)", text: $lastFour).keyboardType(.numberPad)
                        .onChange(of: lastFour) { _, new in let d = ManualForm.lastFour(new); if d != new { lastFour = d } }
                }
                Section("Color") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(CardColor.presets, id: \.self) { hex in
                                Button { colorHex = hex } label: {
                                    Circle().fill(Color(hex: hex)).frame(width: 34, height: 34)
                                        .overlay(Circle().strokeBorder(.black.opacity(CardStyle(hex: hex).needsOutline ? 0.2 : 0), lineWidth: 0.5))
                                        .padding(3)
                                        .overlay(Circle().strokeBorder(hex == colorHex ? Theme.accent : .clear, lineWidth: 2.5))
                                }
                                .accessibilityLabel("Color \(hex)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    ColorPicker("Custom color", selection: Binding(get: { Color(hex: colorHex) }, set: { colorHex = HexColor.hexString(from: $0) }),
                                supportsOpacity: false)
                }
            }
            .navigationTitle("Manual card").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        try? app.ledger.addManualCard(name: name, mask: lastFour, colorHex: colorHex)
                        app.didEdit()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
