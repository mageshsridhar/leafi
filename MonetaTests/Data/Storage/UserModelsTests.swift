import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct UserModelsTests {
    @Test func userDataSurvivesReopen() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "moneta-\(UUID().uuidString).store")
        defer { MonetaStore.deleteFiles(at: url) }
        do {
            let container = try MonetaStore.container(at: url)
            let context = container.mainContext
            context.insert(CardSettingsRecord(accountID: "acc-1", colorHex: "#FFFFFF", nickname: "Cash Back", countsTowardBudgets: false))
            context.insert(TransactionEditRecord(transactionID: "t-1", categoryOverride: "TRAVEL", isExcluded: true, note: "Trip"))
            let budget = BudgetRecord(category: "FOOD_AND_DRINK", startMonth: "2026-06")
            context.insert(budget)
            budget.changes.append(BudgetChangeRecord(month: "2026-06", amount: 500, mode: "rollOverAll"))
            budget.changes.append(BudgetChangeRecord(month: "2026-11", amount: 300, mode: nil))
            context.insert(RecurringEditRecord(streamID: "s-1", kindOverride: "bill", isHidden: true, isTracked: false))
            try context.save()
        }
        let container = try MonetaStore.container(at: url)
        let context = container.mainContext
        let card = try #require(try context.fetch(FetchDescriptor<CardSettingsRecord>()).first)
        #expect(card.nickname == "Cash Back" && card.colorHex == "#FFFFFF" && !card.countsTowardBudgets)
        let edit = try #require(try context.fetch(FetchDescriptor<TransactionEditRecord>()).first)
        #expect(edit.note == "Trip" && edit.isExcluded && edit.categoryOverride == "TRAVEL")
        let budget = try #require(try context.fetch(FetchDescriptor<BudgetRecord>()).first)
        #expect(budget.changes.count == 2)
        #expect(Set(budget.changes.map(\.month)) == ["2026-06", "2026-11"])
        #expect(try context.fetch(FetchDescriptor<RecurringEditRecord>()).first?.isHidden == true)
    }

    @Test func deletingABudgetDeletesItsChanges() throws {
        let container = try MonetaStore.inMemory()
        let context = container.mainContext
        let budget = BudgetRecord(category: "FOOD_AND_DRINK", startMonth: "2026-06")
        context.insert(budget)
        budget.changes.append(BudgetChangeRecord(month: "2026-06", amount: 500, mode: "rollOverAll"))
        try context.save()
        context.delete(budget)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<BudgetChangeRecord>()).isEmpty)
    }

    @Test func userRecordsHaveSafeDefaults() {
        let card = CardSettingsRecord(accountID: "a")
        #expect(card.countsTowardBudgets && card.colorHex == nil && card.nickname == nil)
        let edit = TransactionEditRecord(transactionID: "t")
        #expect(!edit.isExcluded && edit.note == nil)
    }
}

/// E-10 guard: released schema versions must never change. If this fails, you edited a
/// released `SchemaVn` model. Revert it and add a new schema version with a migration stage.
struct SchemaFreezeTests {
    @Test func schemaV1IsFrozen() {
        #expect(SchemaFingerprint.of(SchemaV1.self) == SchemaFingerprint.v1)
    }

    @Test func schemaV2IsFrozen() {
        #expect(SchemaFingerprint.of(SchemaV2.self) == SchemaFingerprint.v2)
    }

    @Test func schemaV3IsFrozen() {
        #expect(SchemaFingerprint.of(SchemaV3.self) == SchemaFingerprint.v3)
    }
}
