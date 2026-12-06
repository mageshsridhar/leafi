import Foundation
import Security

/// Names of stored secrets. `account` strings are stored in the Keychain; never change them.
enum SecretKey: Hashable, Sendable {
    case plaidClientID(PlaidEnvironment)
    case plaidSecret(PlaidEnvironment)
    case accessToken(itemID: String)

    static let accessTokenPrefix = "plaid.accessToken."

    var account: String {
        switch self {
        case .plaidClientID(let env): "plaid.\(env.rawValue).clientID"
        case .plaidSecret(let env): "plaid.\(env.rawValue).secret"
        case .accessToken(let itemID): "\(Self.accessTokenPrefix)\(itemID)"
        }
    }
}

/// Stores secrets (E-9: tests and features depend on this, not on the Keychain directly).
protocol SecretStore: Sendable {
    func read(_ key: SecretKey) async throws -> String?
    func save(_ value: String, for key: SecretKey) async throws
    func delete(_ key: SecretKey) async throws
    /// The item IDs of every saved bank access key.
    func accessTokenItemIDs() async throws -> [String]
}

struct KeychainError: Error, Equatable {
    let status: OSStatus
}

/// Keychain-backed secrets, readable only while the phone is unlocked and never synced or
/// backed up to another device (PL-1, PL-5). An actor keeps Keychain calls off the main thread (E-14).
actor KeychainStore: SecretStore {
    private let service: String

    init(service: String = "dev.leafi.app") {
        self.service = service
    }

    func read(_ key: SecretKey) throws -> String? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw KeychainError(status: status) }
        return String(decoding: data, as: UTF8.self)
    }

    func save(_ value: String, for key: SecretKey) throws {
        let data = Data(value.utf8)
        let update: [String: Any] = [kSecValueData as String: data,
                                     kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        let status = SecItemUpdate(baseQuery(key) as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery(key)
            add.merge(update) { $1 }
            let addStatus = SecItemAdd(add as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
        } else if status != errSecSuccess {
            throw KeychainError(status: status)
        }
    }

    func delete(_ key: SecretKey) throws {
        let status = SecItemDelete(baseQuery(key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainError(status: status) }
    }

    func accessTokenItemIDs() throws -> [String] {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service,
                                    kSecReturnAttributes as String: true,
                                    kSecMatchLimit as String: kSecMatchLimitAll]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else { throw KeychainError(status: status) }
        let prefix = SecretKey.accessTokenPrefix
        return items.compactMap { $0[kSecAttrAccount as String] as? String }
            .filter { $0.hasPrefix(prefix) }
            .map { String($0.dropFirst(prefix.count)) }
    }

    private func baseQuery(_ key: SecretKey) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key.account]
    }
}
