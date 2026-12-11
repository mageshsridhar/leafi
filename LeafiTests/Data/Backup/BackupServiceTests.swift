import Foundation
import SwiftData
import Testing
@testable import Leafi

@MainActor
struct BackupServiceTests {
    func settings() -> AppSettings { AppSettings(defaults: UserDefaults(suiteName: "dev.leafi.tests.\(UUID().uuidString)")!) }

    func seededSource() throws -> (ModelContainer, AppSettings) {
        let container = try LeafiStore.inMemory()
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
        let cash = try ledger.addManualCard(name: "Cash", mask: "9999", colorHex: "#0D6B55")
        _ = try ledger.addManualTransaction(cardID: cash, amount: Decimal(string: "12.50")!, merchant: "Farmers Market", category: .foodAndDrink, date: LocalDate(year: 2026, month: 11, day: 20), recurring: .weekly, today: LocalDate(year: 2026, month: 11, day: 20))
        let s = settings(); s.requireFaceID = false; s.theme = .dark
        return (container, s)
    }

    @Test func restoresEverythingIntoAFreshStore() async throws {
        let (source, sourceSettings) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: sourceSettings, iterations: 1_000).makeBackup(password: "pw")

        let target = try LeafiStore.inMemory(), targetSettings = settings()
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
        // Manual cards, expenses and recurring schedules exist only on the phone, so they must be in the backup.
        let manual = try #require(try ledger.cards().first { $0.isManual })
        #expect(manual.name == "Cash" && manual.mask == "9999")
        #expect(try ledger.transactions().first { $0.isManual }?.merchantName == "Farmers Market")
        let manualStream = try #require(try ledger.recurringStreams().first { $0.isManual })
        #expect(manualStream.merchantName == "Farmers Market" && manualStream.frequency == .weekly)
    }

    @Test func wrongPasswordChangesNothing() async throws {
        let (source, s) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: s, iterations: 1_000).makeBackup(password: "pw")
        let target = try LeafiStore.inMemory()
        try Ledger(context: target.mainContext).setNote("Keep me", forTransaction: "x")
        await #expect(throws: BackupError.wrongPassword) {
            try await BackupService(context: target.mainContext, settings: settings(), iterations: 1_000).restore(file, password: "nope")
        }
        #expect(try target.mainContext.fetch(FetchDescriptor<TransactionEditRecord>()).map(\.note) == ["Keep me"])
    }

    @Test func restoreReplacesExistingUserData() async throws {
        let (source, s) = try seededSource()
        let file = try await BackupService(context: source.mainContext, settings: s, iterations: 1_000).makeBackup(password: "pw")
        let target = try LeafiStore.inMemory()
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

struct BackupCompatibilityTests {
    /// Backups made before manual cards existed must still restore.
    @Test func olderPayloadWithoutManualDataDecodes() throws {
        let json = #"{"version":1,"cards":[],"transactionEdits":[],"budgets":[],"recurringEdits":[],"preferences":{"requireFaceID":true,"backgroundRefresh":true,"theme":"system"}}"#
        let payload = try JSONDecoder().decode(BackupPayload.self, from: Data(json.utf8))
        #expect(payload.manualCards == nil && payload.manualTransactions == nil && payload.manualRecurring == nil)
    }
}
