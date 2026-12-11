import Foundation
import SwiftData

/// Version 4 of the stored data (E-10). Same entities and fields as V3, plus `#Index` on
/// frequently filtered/sorted columns (`accountID`, `date`, `itemID`) and `@Attribute(.externalStorage)`
/// on `PlaidItemRecord.logoPNG` so inline SQLite rows stay compact.
///
/// NEVER edit released schema versions (V1–V3).
enum SchemaV4: VersionedSchema {
    static let versionIdentifier = Schema.Version(4, 0, 0)

    static var models: [any PersistentModel.Type] {
        [PlaidItemRecord.self, AccountRecord.self, TransactionRecord.self, RecurringStreamRecord.self,
         CardSettingsRecord.self, TransactionEditRecord.self, BudgetRecord.self, BudgetChangeRecord.self,
         RecurringEditRecord.self, ManualCardRecord.self, ManualTransactionRecord.self]
    }

    @Model final class PlaidItemRecord {
        @Attribute(.unique) var itemID: String
        var institutionID: String
        var institutionName: String
        var primaryColorHex: String?
        @Attribute(.externalStorage) var logoPNG: Data?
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

    @Model final class AccountRecord {
        #Index<AccountRecord>([\.itemID])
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
        #Index<TransactionRecord>([\.accountID], [\.date], [\.accountID, \.date])
        @Attribute(.unique) var transactionID: String
        var accountID: String
        var amount: Decimal
        var date: String
        var authorizedDate: String?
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
        #Index<RecurringStreamRecord>([\.accountID])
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

    @Model final class BudgetRecord {
        @Attribute(.unique) var category: String
        var startMonth: String
        @Relationship(deleteRule: .cascade, inverse: \BudgetChangeRecord.budget)
        var changes: [BudgetChangeRecord] = []

        init(category: String, startMonth: String) {
            self.category = category
            self.startMonth = startMonth
        }
    }

    @Model final class BudgetChangeRecord {
        var month: String
        var amount: Decimal?
        var mode: String?
        var budget: BudgetRecord?

        init(month: String, amount: Decimal?, mode: String?) {
            self.month = month
            self.amount = amount
            self.mode = mode
        }
    }

    @Model final class RecurringEditRecord {
        @Attribute(.unique) var streamID: String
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

    @Model final class ManualTransactionRecord {
        #Index<ManualTransactionRecord>([\.accountID], [\.date])
        @Attribute(.unique) var transactionID: String
        var accountID: String
        var amount: Decimal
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
