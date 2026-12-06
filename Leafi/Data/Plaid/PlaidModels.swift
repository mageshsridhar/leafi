import Foundation

// Plaid API response shapes. Field names follow Plaid's JSON (snake_case is converted).

struct PlaidCategory: Decodable, Sendable, Equatable {
    let primary: String
    let detailed: String?
}

struct PlaidLocation: Decodable, Sendable, Equatable {
    let city: String?
    let region: String?
}

struct PlaidAccount: Decodable, Sendable, Equatable {
    let accountId: String
    let name: String
    let officialName: String?
    let mask: String?
    let type: String
    let subtype: String?
}

struct PlaidTransaction: Decodable, Sendable, Equatable {
    let transactionId: String
    let accountId: String
    let amount: Decimal
    let date: String
    let authorizedDate: String?
    /// When the bank provides it: ISO 8601 time of the transaction / authorization.
    var datetime: String? = nil
    var authorizedDatetime: String? = nil
    let merchantName: String?
    let name: String
    let pending: Bool
    let pendingTransactionId: String?
    let logoUrl: String?
    let personalFinanceCategory: PlaidCategory?
    let location: PlaidLocation?

    /// The merchant's clean name when Plaid knows it, otherwise the raw description.
    var displayName: String { merchantName ?? name }
}

struct TransactionsSyncPage: Sendable, Equatable {
    let accounts: [PlaidAccount]
    let added: [PlaidTransaction]
    let modified: [PlaidTransaction]
    let removedIDs: [String]
    let nextCursor: String
    let hasMore: Bool
}

struct PlaidRecurringStream: Decodable, Sendable, Equatable {
    struct Amount: Decodable, Sendable, Equatable { let amount: Decimal }

    let streamId: String
    let accountId: String
    let description: String
    let merchantName: String?
    let frequency: String
    let lastAmount: Amount
    let predictedNextDate: String?
    let status: String
    let isActive: Bool
    let personalFinanceCategory: PlaidCategory?
    let transactionIds: [String]
    /// Set by the client from which list the stream came in.
    var direction: RecurringDirection = .outflow

    var displayName: String { merchantName ?? description.capitalized }

    enum CodingKeys: String, CodingKey {
        case streamId, accountId, description, merchantName, frequency, lastAmount, predictedNextDate
        case status, isActive, personalFinanceCategory, transactionIds
    }
}

struct PlaidInstitution: Sendable, Equatable {
    let name: String
    let primaryColor: String?
    let logoPNG: Data?
}
