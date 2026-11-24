import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct BackupServiceTests {
    func settings() -> AppSettings { AppSettings(defaults: UserDefaults(suiteName: "dev.moneta.tests.\(UUID().uuidString)")!) }

    func seededSource() throws -> (ModelContainer, AppSettings) {
        let container = try MonetaStore.inMemory()
        let ledger = Ledger(context: container.mainContext)
        try ledger.setCardColor("#FFFFFF", for: "acc")
        try ledger.setNickname("Daily", for: "acc")
        try ledger.setCountsTowardBudgets(false, for: "acc")
        try ledger.setCategory(.travel, forTransaction: "t1")
        try ledger.setNote("Trip", forTransaction: "t1")
        try ledger.setExcluded(true, forTransaction: "t2")
        try ledger.createBudget(.foodAndDrink, amount: 500, mode: .rollOverAll, startingIn: MonthKey(year: 2026, month: 6))
        try ledger.updateBudget(.foodAndDrink, amount: 300, mode: .dontRoll, from: MonthKey(year: 2026, month: 11))
        try ledger.setStreamKind(.bill, for: "s1")
        try ledger.setStreamHidden(true, for: "s1")
        let s = settings(); s.requireFaceID = false; s.theme = .dark
        return (container, s)
    }

    @Test func restoresEverythingIntoAFreshStore() async throws {
        let (source, sourceSettings) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: sourceSettings, iterations: 1_000).makeBackup(password: "pw")

        let target = try MonetaStore.inMemory(), targetSettings = settings()
        try await BackupService(context: target.mainContext, settings: targetSettings, iterations: 1_000).restore(file, password: "pw")

        let ledger = Ledger(context: target.mainContext)
        let card = try #require(try target.mainContext.fetch(FetchDescriptor<CardSettingsRecord>()).first)
        #expect(card.colorHex == "#FFFFFF" && card.nickname == "Daily" && !card.countsTowardBudgets)
        let edits = try target.mainContext.fetch(FetchDescriptor<TransactionEditRecord>(sortBy: [SortDescriptor(\.transactionID)]))
        #expect(edits.map(\.transactionID) == ["t1", "t2"] && edits[0].note == "Trip" && edits[0].categoryOverride == "TRAVEL" && edits[1].isExcluded)
        let plan = try #require(try ledger.budgetPlans().first)
        #expect(plan.amount(in: MonthKey(year: 2026, month: 10)) == 500 && plan.amount(in: MonthKey(year: 2026, month: 11)) == 300)
        #expect(plan.mode(in: MonthKey(year: 2026, month: 11)) == .dontRoll)
        let stream = try #require(try target.mainContext.fetch(FetchDescriptor<RecurringEditRecord>()).first)
        #expect(stream.kindOverride == "bill" && stream.isHidden)
        #expect(!targetSettings.requireFaceID && targetSettings.theme == .dark)
    }

    @Test func wrongPasswordChangesNothing() async throws {
        let (source, s) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: s, iterations: 1_000).makeBackup(password: "pw")
        let target = try MonetaStore.inMemory()
        try Ledger(context: target.mainContext).setNote("Keep me", forTransaction: "x")
        await #expect(throws: BackupError.wrongPassword) {
            try await BackupService(context: target.mainContext, settings: settings(), iterations: 1_000).restore(file, password: "nope")
        }
        #expect(try target.mainContext.fetch(FetchDescriptor<TransactionEditRecord>()).map(\.note) == ["Keep me"])
    }

    @Test func restoreReplacesExistingUserData() async throws {
        let (source, s) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: s, iterations: 1_000).makeBackup(password: "pw")
        let target = try MonetaStore.inMemory()
        try Ledger(context: target.mainContext).createBudget(.travel, amount: 1, mode: .dontRoll, startingIn: MonthKey(year: 2026, month: 1))
        try await BackupService(context: target.mainContext, settings: settings(), iterations: 1_000).restore(file, password: "pw")
        #expect(try Ledger(context: target.mainContext).budgetPlans().map(\.category) == [.foodAndDrink])
    }

    @Test func backupsNeverContainSecretsOrSyncedData() throws {
        let (source, s) = try seededSource()
        let json = String(decoding: try BackupService(context: source.mainContext, settings: s).payloadJSON(), as: UTF8.self)
        #expect(!json.contains("access") && !json.contains("secret") && !json.contains("clientID"))
        #expect(json.contains("\"version\":1"))
    }
}
