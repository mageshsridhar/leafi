import Foundation

/// What a backup holds (B-2): only the user's own data and preferences, never Plaid keys,
/// access tokens or synced data. Fields are optional-tolerant so newer apps read older backups.
struct BackupPayload: Codable, Equatable {
    var version = 1
    var cards: [Card] = []
    var transactionEdits: [TransactionEdit] = []
    var budgets: [Budget] = []
    var recurringEdits: [RecurringEdit] = []
    var preferences: Preferences
    /// Optional so backups made before manual entries existed still decode.
    var manualCards: [ManualCard]? = nil
    var manualTransactions: [ManualTransaction]? = nil
    var manualRecurring: [ManualRecurring]? = nil

    struct ManualCard: Codable, Equatable { var cardID: String; var name: String; var mask: String?; var colorHex: String; var sortOrder: Int }
    struct ManualTransaction: Codable, Equatable { var transactionID: String; var accountID: String; var amount: Decimal; var date: String; var merchantName: String; var categoryPrimary: String }
    struct ManualRecurring: Codable, Equatable { var streamID: String; var accountID: String; var merchantName: String; var categoryPrimary: String; var frequency: String; var lastAmount: Decimal; var predictedNextDate: String? }

    struct Card: Codable, Equatable { var accountID: String; var colorHex: String?; var nickname: String?; var countsTowardBudgets: Bool; var sortOrder: Int }
    struct TransactionEdit: Codable, Equatable { var transactionID: String; var categoryOverride: String?; var isExcluded: Bool; var note: String? }
    struct Budget: Codable, Equatable {
        var category: String; var startMonth: String; var changes: [Change]
        struct Change: Codable, Equatable { var month: String; var amount: Decimal?; var mode: String? }
    }
    struct RecurringEdit: Codable, Equatable { var streamID: String; var kindOverride: String?; var isHidden: Bool; var isTracked: Bool }
    struct Preferences: Codable, Equatable {
        var requireFaceID: Bool
        var backgroundRefresh: Bool
        var theme: String
        var colorblindCharts: Bool? = nil
        var smartAlerts: Bool? = nil
    }
}
