import Testing
@testable import Moneta

struct FeaturesTests {
    @Test func budgetsAreOff() {
        #expect(Features.budgets == false)
    }

    @Test func tabsLeaveOutBudgetsWhenOff() {
        #expect(AppTab.visible(budgets: false) == [.wallet, .analytics, .settings])
        #expect(AppTab.visible(budgets: true) == [.wallet, .budgets, .analytics, .settings])
    }
}
