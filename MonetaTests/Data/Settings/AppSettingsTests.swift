import Foundation
import Testing
@testable import Moneta

@MainActor
struct AppSettingsTests {
    let defaults: UserDefaults

    init() {
        let suite = "dev.moneta.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func freshInstallUsesSafeDefaults() {
        let s = AppSettings(defaults: defaults)
        #expect(s.environment == .sandbox)
        #expect(s.requireFaceID)
        #expect(s.backgroundRefresh)
        #expect(s.theme == .system)
        #expect(s.connectionsUsed(in: .production) == 0)
    }

    @Test func changesPersistAcrossLaunches() {
        let s = AppSettings(defaults: defaults)
        s.environment = .production
        s.requireFaceID = false
        s.backgroundRefresh = false
        s.theme = .dark
        let relaunched = AppSettings(defaults: defaults)
        #expect(relaunched.environment == .production && !relaunched.requireFaceID && !relaunched.backgroundRefresh && relaunched.theme == .dark)
    }

    @Test func connectionCountIsPerEnvironmentAndNeverGoesDown() {
        let s = AppSettings(defaults: defaults)
        s.recordNewConnection(in: .production)
        s.recordNewConnection(in: .production)
        s.recordNewConnection(in: .sandbox)
        #expect(s.connectionsUsed(in: .production) == 2 && s.connectionsUsed(in: .sandbox) == 1)
        #expect(AppSettings(defaults: defaults).connectionsUsed(in: .production) == 2)
    }

    @Test func connectionLimitIsTen() {
        let s = AppSettings(defaults: defaults)
        for _ in 0..<9 { s.recordNewConnection(in: .production) }
        #expect(s.canAddConnection(in: .production))
        s.recordNewConnection(in: .production)
        #expect(!s.canAddConnection(in: .production))
    }

    @Test func unknownStoredValuesFallBackToDefaults() {
        defaults.set("mars", forKey: "settings.plaidEnvironment")
        defaults.set("neon", forKey: "settings.theme")
        let s = AppSettings(defaults: defaults)
        #expect(s.environment == .sandbox && s.theme == .system)
    }
}
