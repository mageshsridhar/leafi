#if DEBUG
import Foundation

/// Fixed example data for the design gallery and screenshots. Never used in release builds.
enum SampleData {
    static let cards: [Card] = [
        Card(id: "debit", itemID: "i1", name: "Everyday Debit", bankName: "First Bank", mask: "4821", colorHex: "#2557E6", countsTowardBudgets: true, needsAttention: false, sortOrder: 0),
        Card(id: "travel", itemID: "i2", name: "Travel Card", bankName: "Summit", mask: "0042", colorHex: "#FF4D5E", countsTowardBudgets: true, needsAttention: false, sortOrder: 1),
        Card(id: "rewards", itemID: "i3", name: "Rewards Card", bankName: "Northline", mask: "7734", colorHex: "#1D1D20", countsTowardBudgets: true, needsAttention: false, sortOrder: 2),
        Card(id: "cashback", itemID: "i4", name: "Cash Back Card", bankName: "Harbor", mask: "5590", colorHex: "#FFFFFF", countsTowardBudgets: true, needsAttention: false, sortOrder: 3),
    ]

    static let transactions: [CardTransaction] = [
        CardTransaction(id: "t1", accountID: "cashback", amount: Decimal(string: "12.00")!, date: LocalDate("2026-11-23")!, merchantName: "Starbucks", category: .foodAndDrink, isPending: true),
        CardTransaction(id: "t2", accountID: "rewards", amount: Decimal(string: "64.21")!, date: LocalDate("2026-11-23")!, merchantName: "Trader Joe's", category: .foodAndDrink),
        CardTransaction(id: "t3", accountID: "travel", amount: Decimal(string: "48.10")!, date: LocalDate("2026-11-22")!, merchantName: "Shell", category: .transportation),
        CardTransaction(id: "t4", accountID: "rewards", amount: Decimal(string: "24.90")!, date: LocalDate("2026-11-22")!, merchantName: "Chipotle", category: .foodAndDrink, note: "Lunch with Sam"),
        CardTransaction(id: "t5", accountID: "debit", amount: Decimal(string: "-2940")!, date: LocalDate("2026-11-21")!, merchantName: "Payroll", category: .income),
        CardTransaction(id: "t6", accountID: "rewards", amount: Decimal(string: "31.40")!, date: LocalDate("2026-11-21")!, merchantName: "Amazon", category: .generalMerchandise),
    ]

    static let spent: [String: Decimal] = [
        "debit": Decimal(string: "1284.10")!, "travel": Decimal(string: "612.40")!,
        "rewards": Decimal(string: "842.75")!, "cashback": Decimal(string: "214.30")!,
    ]
}
#endif
