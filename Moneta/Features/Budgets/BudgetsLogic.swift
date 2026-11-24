import Foundation

/// BU-2: past months and the current month only.
enum MonthSwitcher {
    static func canGoForward(from month: MonthKey, current: MonthKey) -> Bool { month < current }
    static func canGoBack(from month: MonthKey, earliest: MonthKey) -> Bool { month > earliest }
}

enum NewBudgetForm {
    /// A positive amount from what the user typed ("1,250.50", "$80"), or nil.
    static func amount(from text: String) -> Decimal? {
        let cleaned = text.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: "").trimmingCharacters(in: .whitespaces)
        guard let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")), value > 0 else { return nil }
        return value
    }

    static func availableCategories(existing: Set<CategoryID>) -> [CategoryID] {
        CategoryID.budgetable.filter { !existing.contains($0) }
    }
}

extension RolloverMode {
    var label: String {
        switch self {
        case .rollOverAll: "Roll over all"
        case .onlySavings: "Only savings"
        case .dontRoll: "Don't roll"
        }
    }
}

enum RolloverChip {
    static func text(for carried: Decimal) -> String? { carried == 0 ? nil : MoneyFormat.signed(carried, cents: false) }
}
