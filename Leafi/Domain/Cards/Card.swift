import Foundation

/// A linked card or account as the app shows it.
struct Card: Identifiable, Hashable, Sendable {
    /// Plaid account ID, or a generated ID for a manual card.
    let id: String
    var itemID: String
    /// The user's nickname, otherwise Plaid's account name.
    var name: String
    var bankName: String
    var mask: String?
    var colorHex: String
    var countsTowardBudgets: Bool
    var needsAttention: Bool
    var sortOrder: Int
    /// Added by hand, not linked through Plaid.
    var isManual = false
}

/// Card colors (V-13, CL-1).
enum CardColor {
    /// Preset solid colors offered in the color row, in order. Each keeps card text at 4.5:1
    /// (CardContrastTests). Cards already saved with an older value keep it.
    static let presets = ["#1D1D20", "#2557E6", "#0D6B55", "#FF4D5E", "#FF6A3D", "#7442C4", "#C8A24A"]

    /// A stable preset for a card whose bank has no color, so it never changes between launches.
    static func fallback(for accountID: String) -> String {
        let sum = accountID.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return presets[sum % presets.count]
    }
}
