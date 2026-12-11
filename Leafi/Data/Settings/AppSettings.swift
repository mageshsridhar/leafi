import Foundation
import Observation

/// Appearance choice (ST-1). Raw values are stored; never rename.
enum AppTheme: String, CaseIterable, Sendable {
    case system, light, dark
}

/// App preferences, saved in UserDefaults. Every setting has a default, so adding a setting
/// never breaks an existing install (E-13). Keys are stored; never rename them.
@MainActor @Observable
final class AppSettings {
    /// Plaid's Trial plan allows 10 connections for the lifetime of the account (PL-6).
    nonisolated static let connectionLimit = 10

    @ObservationIgnored private let defaults: UserDefaults

    var environment: PlaidEnvironment { didSet { defaults.set(environment.rawValue, forKey: Key.environment) } }
    var requireFaceID: Bool { didSet { defaults.set(requireFaceID, forKey: Key.faceID) } }
    var backgroundRefresh: Bool { didSet { defaults.set(backgroundRefresh, forKey: Key.backgroundRefresh) } }
    var theme: AppTheme { didSet { defaults.set(theme.rawValue, forKey: Key.theme) } }
    var accessibleCharts: Bool { didSet { defaults.set(accessibleCharts, forKey: Key.accessibleCharts) } }
    var smartAlerts: Bool { didSet { defaults.set(smartAlerts, forKey: Key.smartAlerts) } }
    private var connections: [String: Int]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        environment = defaults.string(forKey: Key.environment).flatMap(PlaidEnvironment.init(rawValue:)) ?? .sandbox
        requireFaceID = defaults.object(forKey: Key.faceID) as? Bool ?? true
        backgroundRefresh = defaults.object(forKey: Key.backgroundRefresh) as? Bool ?? true
        theme = defaults.string(forKey: Key.theme).flatMap(AppTheme.init(rawValue:)) ?? .system
        accessibleCharts = defaults.object(forKey: Key.accessibleCharts) as? Bool ?? false
        smartAlerts = defaults.object(forKey: Key.smartAlerts) as? Bool ?? false
        connections = defaults.dictionary(forKey: Key.connections) as? [String: Int] ?? [:]
    }

    func connectionsUsed(in env: PlaidEnvironment) -> Int { connections[env.rawValue] ?? 0 }
    func canAddConnection(in env: PlaidEnvironment) -> Bool { connectionsUsed(in: env) < Self.connectionLimit }

    /// Counts a newly linked bank. Never decremented: removing a bank doesn't return the slot (PL-8).
    func recordNewConnection(in env: PlaidEnvironment) {
        connections[env.rawValue, default: 0] += 1
        defaults.set(connections, forKey: Key.connections)
    }

    private enum Key {
        static let environment = "settings.plaidEnvironment"
        static let faceID = "settings.requireFaceID"
        static let backgroundRefresh = "settings.backgroundRefresh"
        static let theme = "settings.theme"
        static let accessibleCharts = "settings.accessibleCharts"
        static let smartAlerts = "settings.smartAlerts"
        static let connections = "settings.connectionsUsed"
    }
}
