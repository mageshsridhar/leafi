import Foundation
import SwiftData

/// Version 3 of the stored data (E-10). Same as V2 plus manual cards and expenses the user
/// adds without a bank link. Those are user records: sync never touches them (E-12).
///
/// NEVER edit these models once released. To change stored data, copy the models into
/// `SchemaV4`, change them there, and add a stage to `MonetaMigrationPlan`.
///
/// Synced records hold Plaid's data and may be overwritten by any sync.
/// User records hold your edits, are linked to Plaid data by stable IDs, and are never
/// touched by sync (E-12).
enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [PlaidItemRecord.self, AccountRecord.self, TransactionRecord.self, RecurringStreamRecord.self,
         CardSettingsRecord.self, TransactionEditRecord.self, BudgetRecord.self, BudgetChangeRecord.self,
         RecurringEditRecord.self, ManualCardRecord.self, ManualTransactionRecord.self]
    }

    /// A bank login linked through Plaid. The access token lives in the Keychain, keyed by `itemID`.
    @Model final class PlaidItemRecord {
        @Attribute(.unique) var itemID: String
        var institutionID: String
        var institutionName: String
        var primaryColorHex: String?
        var logoPNG: Data?
        /// `/transactions/sync` cursor.
        var cursor: String?
        var needsAttention: Bool = false
        var recurringFetchedAt: Date?
        var createdAt: Date = Date.now

        init(itemID: String, institutionID: String, institutionName: String) {
            self.itemID = itemID
            self.institutionID = institutionID
            self.institutionName = institutionName
        }
    }

    /// A card or account inside an item.
    @Model final class AccountRecord {
        @Attribute(.unique) var accountID: String
        var itemID: String
        var name: String
        var officialName: String?
        var mask: String?
        var type: String
        var subtype: String?

        init(accountID: String, itemID: String, name: String, mask: String?, type: String) {
            self.accountID = accountID
            self.itemID = itemID
            self.name = name
            self.mask = mask
            self.type = type
        }
    }

    @Model final class TransactionRecord {
        @Attribute(.unique) var transactionID: String
        var accountID: String
        /// Positive = money out (Plaid's convention).
        var amount: Decimal
        /// `yyyy-MM-dd`, see `LocalDate`.
        var date: String
        var authorizedDate: String?
        /// ISO 8601 timestamps from Plaid; nil when the bank doesn't provide a time. (Added in V2.)
        var datetime: String?
        var authorizedDatetime: String?
        var merchantName: String
        var categoryPrimary: String
        var categoryDetailed: String?
        var isPending: Bool = false
        var pendingTransactionID: String?
        var logoURL: String?
        var city: String?
        var region: String?

        init(transactionID: String, accountID: String, amount: Decimal, date: String,
             merchantName: String, categoryPrimary: String) {
            self.transactionID = transactionID
            self.accountID = accountID
            self.amount = amount
            self.date = date
            self.merchantName = merchantName
            self.categoryPrimary = categoryPrimary
        }
    }

    @Model final class RecurringStreamRecord {
        @Attribute(.unique) var streamID: String
        var accountID: String
        var merchantName: String
        var categoryPrimary: String
        var categoryDetailed: String?
        var frequency: String
        var direction: String
        var status: String
        var lastAmount: Decimal
        var previousAmount: Decimal?
        var predictedNextDate: String?
        var logoURL: String?

        init(streamID: String, accountID: String, merchantName: String, categoryPrimary: String,
             frequency: String, direction: String, status: String, lastAmount: Decimal) {
            self.streamID = streamID
            self.accountID = accountID
            self.merchantName = merchantName
            self.categoryPrimary = categoryPrimary
            self.frequency = frequency
            self.direction = direction
            self.status = status
            self.lastAmount = lastAmount
        }
    }

    // MARK: - User records (never written by sync)

    /// Card color, nickname and budget setting (CL-1 to CL-3), keyed by Plaid account ID.
    @Model final class CardSettingsRecord {
        @Attribute(.unique) var accountID: String
        var colorHex: String?
        var nickname: String?
        var countsTowardBudgets: Bool = true
        var sortOrder: Int = 0

        init(accountID: String, colorHex: String? = nil, nickname: String? = nil, countsTowardBudgets: Bool = true) {
            self.accountID = accountID
            self.colorHex = colorHex
            self.nickname = nickname
            self.countsTowardBudgets = countsTowardBudgets
        }
    }

    /// Category change, exclusion and note for one transaction (T-2, T-5, T-6).
    @Model final class TransactionEditRecord {
        @Attribute(.unique) var transactionID: String
        var categoryOverride: String?
        var isExcluded: Bool = false
        var note: String?

        init(transactionID: String, categoryOverride: String? = nil, isExcluded: Bool = false, note: String? = nil) {
            self.transactionID = transactionID
            self.categoryOverride = categoryOverride
            self.isExcluded = isExcluded
            self.note = note
        }
    }

    /// A budget for one category. Its amount and rollover mode live in `changes`.
    @Model final class BudgetRecord {
        @Attribute(.unique) var category: String
        /// `MonthKey.id`, e.g. "2026-06".
        var startMonth: String
        @Relationship(deleteRule: .cascade, inverse: \BudgetChangeRecord.budget)
        var changes: [BudgetChangeRecord] = []

        init(category: String, startMonth: String) {
            self.category = category
            self.startMonth = startMonth
        }
    }

    /// An amount and/or rollover-mode change that takes effect in `month` (BD-3, BD-5).
    @Model final class BudgetChangeRecord {
        var month: String
        var amount: Decimal?
        /// `RolloverMode.rawValue`.
        var mode: String?
        var budget: BudgetRecord?

        init(month: String, amount: Decimal?, mode: String?) {
            self.month = month
            self.amount = amount
            self.mode = mode
        }
    }

    /// Subscription/bill choice, hidden and tracked flags for one recurring stream (R-6, R-7, BR-10).
    @Model final class RecurringEditRecord {
        @Attribute(.unique) var streamID: String
        /// `RecurringKind.rawValue`.
        var kindOverride: String?
        var isHidden: Bool = false
        var isTracked: Bool = false

        init(streamID: String, kindOverride: String? = nil, isHidden: Bool = false, isTracked: Bool = false) {
            self.streamID = streamID
            self.kindOverride = kindOverride
            self.isHidden = isHidden
            self.isTracked = isTracked
        }
    }

    /// A card the user tracks by hand (no bank link). Added in V3.
    @Model final class ManualCardRecord {
        @Attribute(.unique) var cardID: String
        var name: String
        var mask: String?
        var colorHex: String
        var sortOrder: Int = 0
        var createdAt: Date = Date.now

        init(cardID: String, name: String, mask: String?, colorHex: String) {
            self.cardID = cardID
            self.name = name
            self.mask = mask
            self.colorHex = colorHex
        }
    }

    /// An expense the user entered by hand, on a manual or linked card. Added in V3.
    @Model final class ManualTransactionRecord {
        @Attribute(.unique) var transactionID: String
        var accountID: String
        /// Positive = money out, like Plaid.
        var amount: Decimal
        /// `yyyy-MM-dd`.
        var date: String
        var merchantName: String
        var categoryPrimary: String
        var createdAt: Date = Date.now

        init(transactionID: String, accountID: String, amount: Decimal, date: String, merchantName: String, categoryPrimary: String) {
            self.transactionID = transactionID
            self.accountID = accountID
            self.amount = amount
            self.date = date
            self.merchantName = merchantName
            self.categoryPrimary = categoryPrimary
        }
    }
}
