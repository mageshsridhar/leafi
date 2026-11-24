import Foundation

extension CategoryID {
    /// SF Symbol for category icons (budget rows and charts).
    var symbol: String { Self.symbols[self] ?? "tag" }

    private static let symbols: [CategoryID: String] = [
        .foodAndDrink: "fork.knife", .generalMerchandise: "bag", .transportation: "car",
        .travel: "airplane", .entertainment: "popcorn", .rentAndUtilities: "house",
        .generalServices: "wrench.and.screwdriver", .personalCare: "sparkles", .medical: "cross.case",
        .homeImprovement: "hammer", .bankFees: "building.columns", .governmentAndNonProfit: "heart",
        .other: "ellipsis.circle", .income: "arrow.down.circle", .transferIn: "arrow.down.to.line",
        .transferOut: "arrow.up.to.line", .loanPayments: "creditcard",
    ]
}
