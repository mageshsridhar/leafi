import Foundation
import Testing
@testable import Moneta

struct SettingsLogicTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func lastSyncedReadsNaturally() {
        #expect(SettingsText.lastSynced(nil, now: now) == "Never")
        #expect(SettingsText.lastSynced(now.addingTimeInterval(-20), now: now) == "Just now")
        #expect(SettingsText.lastSynced(now.addingTimeInterval(-120), now: now) == "2 min ago")
        #expect(SettingsText.lastSynced(now.addingTimeInterval(-3 * 3600), now: now) == "3 hr ago")
    }

    @Test func keysNeedBothValues() {
        #expect(KeysForm.credentials(clientID: " abc ", secret: "def") == PlaidCredentials(clientID: "abc", secret: "def"))
        #expect(KeysForm.credentials(clientID: "", secret: "def") == nil)
        #expect(KeysForm.credentials(clientID: "abc", secret: "  ") == nil)
    }

    @Test func modeNames() {
        #expect(PlaidEnvironment.sandbox.label == "Sandbox")
        #expect(PlaidEnvironment.production.label == "Live · Trial plan")
        #expect(AppTheme.allCases.map(\.label) == ["System", "Light", "Dark"])
    }
}
