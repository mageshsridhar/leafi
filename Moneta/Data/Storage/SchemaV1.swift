import Foundation
import SwiftData

/// Version 1 of the stored data (E-10).
///
/// NEVER edit these models once released. To change stored data, copy the models into
/// `SchemaV2`, change them there, and add a stage to `MonetaMigrationPlan`.
///
/// Synced records hold Plaid's data and may be overwritten by any sync.
/// User records (added separately) hold your edits and are never touched by sync (E-12).
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [PlaidItemRecord.self, AccountRecord.self, TransactionRecord.self, RecurringStreamRecord.self]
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
}
