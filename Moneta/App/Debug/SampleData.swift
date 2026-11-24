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

    static let spent: [String: Decimal] = [
        "debit": Decimal(string: "1284.10")!, "travel": Decimal(string: "612.40")!,
        "rewards": Decimal(string: "842.75")!, "cashback": Decimal(string: "214.30")!,
    ]
}
#endif
