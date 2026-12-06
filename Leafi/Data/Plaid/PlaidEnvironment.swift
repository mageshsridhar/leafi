import Foundation

/// Which Plaid environment the app talks to (PL-2). Raw values are stored; never rename.
enum PlaidEnvironment: String, Codable, CaseIterable, Sendable {
    case sandbox
    /// Live data on the Trial plan.
    case production

    var baseURL: URL {
        switch self {
        case .sandbox: URL(string: "https://sandbox.plaid.com")!
        case .production: URL(string: "https://production.plaid.com")!
        }
    }
}
