import Foundation

/// One parsed row from a bank CSV export, ready to preview and import onto a card.
struct ImportedTransaction: Identifiable, Hashable, Sendable {
    let id: Int
    let date: LocalDate
    let merchant: String
    let category: CategoryID
    /// Positive = expense, negative = refund/credit (matches Plaid & Leafi convention).
    let amount: Decimal
}

enum CSVImportError: LocalizedError, Equatable {
    case emptyFile
    case missingColumns
    case noTransactions

    var errorDescription: String? {
        switch self {
        case .emptyFile: "This CSV file is empty."
        case .missingColumns: "Couldn't find Date, Merchant/Description, and Amount (or Debit/Credit) columns."
        case .noTransactions: "No valid transactions were found in this file."
        }
    }
}

/// Parses standard bank CSVs (single Amount or split Debit/Credit columns), maps bank category
/// names into Leafi's `CategoryID`, and deduplicates against existing card transactions.
enum TransactionCSVImport {
    static func parse(_ text: String, invertSigns: Bool = false) throws -> [ImportedTransaction] {
        let stripped = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        let rows = parseCSVRows(stripped).filter { row in row.contains { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
        guard let headerRow = rows.first, rows.count >= 2 else { throw CSVImportError.emptyFile }

        let headers = headerRow.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        let dateCol = headers.firstIndex { $0 == "date" || $0 == "transaction date" || $0 == "trans. date" || $0 == "posted date" || $0 == "post date" }
        let merchantCol = headers.firstIndex { $0 == "merchant" || $0 == "description" || $0 == "name" || $0 == "payee" || $0 == "merchant name" }
        let amountCol = headers.firstIndex { $0 == "amount" || $0 == "amount (usd)" }
        let debitCol = headers.firstIndex { $0 == "debit" || $0 == "charge" }
        let creditCol = headers.firstIndex { $0 == "credit" }
        let categoryCol = headers.firstIndex { $0 == "category" }

        guard let dateCol, let merchantCol, (amountCol != nil || debitCol != nil || creditCol != nil) else {
            throw CSVImportError.missingColumns
        }

        var result: [ImportedTransaction] = []
        result.reserveCapacity(rows.count - 1)
        var nextID = 0

        for row in rows.dropFirst() {
            guard dateCol < row.count, merchantCol < row.count else { continue }
            guard let date = parseDate(row[dateCol]) else { continue }
            let merchant = row[merchantCol].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !merchant.isEmpty else { continue }

            let rawAmount: Decimal?
            if let amountCol, amountCol < row.count {
                rawAmount = parseAmount(row[amountCol])
            } else {
                let debit = (debitCol != nil && debitCol! < row.count) ? parseAmount(row[debitCol!]) : nil
                let credit = (creditCol != nil && creditCol! < row.count) ? parseAmount(row[creditCol!]) : nil
                if let d = debit, d != 0 {
                    rawAmount = abs(d)
                } else if let c = credit, c != 0 {
                    rawAmount = -abs(c)
                } else {
                    rawAmount = nil
                }
            }

            guard var amount = rawAmount, amount != 0 else { continue }
            if invertSigns { amount = -amount }

            let rawCat = (categoryCol != nil && categoryCol! < row.count) ? row[categoryCol!] : ""
            let category = mapCategory(rawCat)
            result.append(ImportedTransaction(id: nextID, date: date, merchant: merchant, category: category, amount: amount))
            nextID += 1
        }

        guard !result.isEmpty else { throw CSVImportError.noTransactions }
        return result.sorted { a, b in a.date != b.date ? a.date > b.date : a.id < b.id }
    }

    /// Removes rows that already match an existing transaction on the card by `(date, amount)`
    /// using a multiset count so overlapping imports never duplicate while identical same-day
    /// purchases in a fresh import are all kept.
    static func deduplicate(_ candidates: [ImportedTransaction], existing: [CardTransaction]) -> (unique: [ImportedTransaction], duplicateCount: Int) {
        struct Key: Hashable { let date: LocalDate; let amount: Decimal }
        var available: [Key: Int] = [:]
        available.reserveCapacity(existing.count)
        for tx in existing {
            available[Key(date: tx.effectiveDate, amount: tx.amount), default: 0] += 1
        }

        var unique: [ImportedTransaction] = []
        unique.reserveCapacity(candidates.count)
        var dupes = 0
        for item in candidates {
            let key = Key(date: item.date, amount: item.amount)
            if let count = available[key], count > 0 {
                available[key] = count - 1
                dupes += 1
            } else {
                unique.append(item)
            }
        }
        return (unique, dupes)
    }

    static func mapCategory(_ raw: String) -> CategoryID {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .other }
        let upper = trimmed.uppercased().replacingOccurrences(of: " ", with: "_")
        if CategoryID.allKnown.contains(where: { $0.rawValue == upper }) {
            return CategoryID(rawValue: upper)
        }
        let lower = trimmed.lowercased()
        if lower.contains("dining") || lower.contains("restaurant") || lower.contains("food") || lower.contains("grocery") || lower.contains("groceries") || lower.contains("coffee") || lower.contains("bar") {
            return .foodAndDrink
        }
        if lower.contains("merchandise") || lower.contains("shopping") || lower.contains("retail") || lower.contains("electronics") || lower.contains("clothing") {
            return .generalMerchandise
        }
        if lower.contains("gas") || lower.contains("auto") || lower.contains("transit") || lower.contains("transport") || lower.contains("parking") || lower.contains("fuel") {
            return .transportation
        }
        if lower.contains("travel") || lower.contains("airline") || lower.contains("hotel") || lower.contains("lodging") || lower.contains("flight") {
            return .travel
        }
        if lower.contains("entertain") || lower.contains("movie") || lower.contains("streaming") || lower.contains("music") {
            return .entertainment
        }
        if lower.contains("rent") || lower.contains("utilit") || lower.contains("phone") || lower.contains("internet") || lower.contains("bill") {
            return .rentAndUtilities
        }
        if lower.contains("health") || lower.contains("medical") || lower.contains("pharmacy") || lower.contains("doctor") {
            return .medical
        }
        if lower.contains("personal") || lower.contains("gym") || lower.contains("fitness") || lower.contains("salon") {
            return .personalCare
        }
        if lower.contains("home") || lower.contains("hardware") || lower.contains("furniture") {
            return .homeImprovement
        }
        if lower.contains("service") || lower.contains("insurance") {
            return .generalServices
        }
        if lower.contains("fee") || lower.contains("interest") {
            return .bankFees
        }
        if lower.contains("payment") || lower.contains("credit") && lower.contains("card") {
            return .loanPayments
        }
        return .other
    }

    static func parseDate(_ raw: String) -> LocalDate? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let iso = LocalDate(s) { return iso }
        // MM/dd/yyyy, M/d/yyyy, MM/dd/yy, MM-dd-yyyy
        let slashParts = s.split(whereSeparator: { $0 == "/" || $0 == "-" })
        if slashParts.count == 3,
           let a = Int(slashParts[0]), let b = Int(slashParts[1]), let c = Int(slashParts[2]) {
            if a >= 1900 {
                // yyyy/M/d
                return validDate(year: a, month: b, day: c)
            } else {
                let year = c < 100 ? 2000 + c : c
                return validDate(year: year, month: a, day: b)
            }
        }
        // "Aug 30, 2026" or "Aug 30 2026"
        let words = s.replacingOccurrences(of: ",", with: "").split(separator: " ")
        if words.count == 3,
           let month = monthIndex(String(words[0])),
           let day = Int(words[1]),
           let year = Int(words[2]) {
            return validDate(year: year < 100 ? 2000 + year : year, month: month, day: day)
        }
        return nil
    }

    static func parseAmount(_ raw: String) -> Decimal? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        var negative = false
        if s.hasPrefix("(") && s.hasSuffix(")") {
            negative = true
            s = String(s.dropFirst().dropLast())
        }
        s = s.replacingOccurrences(of: "$", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")
        if s.hasPrefix("+") { s = String(s.dropFirst()) }
        guard let value = Decimal(string: s) else { return nil }
        return negative ? -abs(value) : value
    }

    private static func validDate(year: Int, month: Int, day: Int) -> LocalDate? {
        guard (1...12).contains(month), day >= 1, day <= MonthKey(year: year, month: month).numberOfDays else { return nil }
        return LocalDate(year: year, month: month, day: day)
    }

    private static func monthIndex(_ name: String) -> Int? {
        let prefix = String(name.prefix(3)).lowercased()
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        return months.firstIndex(of: prefix).map { $0 + 1 }
    }

    /// RFC-4180 CSV tokenizer supporting quoted fields, embedded commas, and escaped `""`.
    private static func parseCSVRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var i = text.startIndex

        while i < text.endIndex {
            let ch = text[i]
            if inQuotes {
                if ch == "\"" {
                    let next = text.index(after: i)
                    if next < text.endIndex && text[next] == "\"" {
                        field.append("\"")
                        i = text.index(after: next)
                        continue
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(ch)
                }
            } else {
                if ch == "\"" && field.isEmpty {
                    inQuotes = true
                } else if ch == "," {
                    row.append(field)
                    field = ""
                } else if ch == "\r\n" || ch == "\r" || ch == "\n" {
                    row.append(field)
                    field = ""
                    rows.append(row)
                    row = []
                } else {
                    field.append(ch)
                }
            }
            i = text.index(after: i)
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}
