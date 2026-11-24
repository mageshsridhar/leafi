import Testing
@testable import Moneta

struct HealthLabelTests {
    @Test func healthReadsAsPlainWords() {
        #expect(BudgetHealth.onTrack.label == "on track")
        #expect(BudgetHealth.spendingFast.label == "spending fast")
        #expect(BudgetHealth.over.label == "over budget")
    }

    @Test func monthNamesAreFull() {
        #expect(MonthKey(year: 2026, month: 11).name == "November")
        #expect(MonthKey(year: 2026, month: 11).shortName == "Nov")
    }
}
