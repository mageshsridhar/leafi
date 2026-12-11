import SwiftUI
import UniformTypeIdentifiers

/// Imports historical transactions from a CSV file directly onto a card (linked or manual),
/// with live preview, sign-flip / cutoff options, and automatic deduplication.
struct ImportTransactionsSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let card: Card

    @State private var pickingFile = false
    @State private var fileName: String?
    @State private var rawCSV: String?
    @State private var invertSigns = false
    @State private var filterBeforeDate = false
    @State private var cutoffDate = Date.now
    @State private var errorMessage: String?

    var body: some View {
        let today = LocalDate(.now, calendar: .current)
        let parsed = computePreview()

        NavigationStack {
            Form {
                Section {
                    LabeledContent("Card") {
                        HStack(spacing: 8) {
                            MiniCardBadge(colorHex: card.colorHex, width: 24)
                            Text(card.mask.map { "\(card.name) •• \($0)" } ?? card.name)
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    Button {
                        pickingFile = true
                    } label: {
                        HStack {
                            Label(fileName ?? "Choose CSV file", systemImage: "doc.text")
                            Spacer()
                            Text(fileName == nil ? "Browse" : "Change")
                                .font(.footnote)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .tint(.primary)
                } footer: {
                    Text("Accepts standard bank CSVs with Date, Description/Merchant, and Amount (or Debit/Credit) columns.")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.negative)
                    }
                }

                if rawCSV != nil, errorMessage == nil {
                    Section("Options") {
                        Toggle("Flip +/− signs", isOn: $invertSigns)
                            .tint(Theme.accent)
                        Toggle("Only before date", isOn: $filterBeforeDate.animation(.snappy))
                            .tint(Theme.accent)
                        if filterBeforeDate {
                            DatePicker("Before", selection: $cutoffDate, displayedComponents: .date)
                        }
                    }

                    Section("Summary") {
                        LabeledContent("Ready to import", value: "\(parsed.unique.count)")
                            .monospacedDigit()
                        if parsed.duplicateCount > 0 {
                            LabeledContent("Duplicates skipped", value: "\(parsed.duplicateCount)")
                                .foregroundStyle(Theme.secondaryText)
                                .monospacedDigit()
                        }
                        if let first = parsed.unique.last?.date, let last = parsed.unique.first?.date {
                            LabeledContent("Date range", value: "\(ManualForm.formattedDate(first, relativeTo: today)) – \(ManualForm.formattedDate(last, relativeTo: today))")
                        }
                        let net = parsed.unique.reduce(Decimal(0)) { $0 + $1.amount }
                        LabeledContent("Net total", value: MoneyFormat.transaction(net))
                            .monospacedDigit()
                    }

                    if !parsed.unique.isEmpty {
                        Section("Preview") {
                            ForEach(parsed.unique.prefix(15)) { tx in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.merchant)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
                                        Text("\(ManualForm.formattedDate(tx.date, relativeTo: today)) · \(tx.category.displayName)")
                                            .font(.caption)
                                            .foregroundStyle(Theme.secondaryText)
                                    }
                                    Spacer()
                                    Text(MoneyFormat.transaction(tx.amount))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(tx.amount < 0 ? Theme.positive : .primary)
                                        .monospacedDigit()
                                }
                            }
                            if parsed.unique.count > 15 {
                                Text("And \(parsed.unique.count - 15) more transactions")
                                    .font(.footnote)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Import transactions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") {
                        _ = try? app.ledger.importManualTransactions(parsed.unique, cardID: card.id)
                        app.didEdit()
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        dismiss()
                    }
                    .disabled(parsed.unique.isEmpty || errorMessage != nil)
                }
            }
            .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
                loadFile(result)
            }
        }
    }

    private func computePreview() -> (unique: [ImportedTransaction], duplicateCount: Int) {
        guard let rawCSV else { return ([], 0) }
        guard var candidates = try? TransactionCSVImport.parse(rawCSV, invertSigns: invertSigns) else {
            return ([], 0)
        }
        if filterBeforeDate {
            let cutoff = LocalDate(cutoffDate, calendar: .current)
            candidates = candidates.filter { $0.date < cutoff }
        }
        let existing = app.snapshot().transactions.filter { $0.accountID == card.id }
        return TransactionCSVImport.deduplicate(candidates, existing: existing)
    }

    private func loadFile(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                    errorMessage = "Couldn't read text from this file."
                    return
                }
                _ = try TransactionCSVImport.parse(text, invertSigns: invertSigns)
                rawCSV = text
                fileName = url.lastPathComponent
                errorMessage = nil
            } catch {
                rawCSV = nil
                fileName = url.lastPathComponent
                errorMessage = error.localizedDescription
            }
        }
    }
}
