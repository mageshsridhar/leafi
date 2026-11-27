import Testing
@testable import Moneta

struct FeaturesTests {
    @Test func budgetsAreOff() {
        #expect(Features.budgets == false)
    }

    @Test func tabsLeaveOutBudgetsWhenOff() {
        #expect(AppTab.visible(budgets: false, walletEmpty: false) == [.wallet, .analytics, .settings])
        #expect(AppTab.visible(budgets: true, walletEmpty: false) == [.wallet, .budgets, .analytics, .settings])
    }

    /// Before the first card is added there's nothing to analyse, budget or search: only the
    /// Wallet (to add one) and Settings show.
    @Test func anEmptyWalletShowsOnlyWalletAndSettings() {
        #expect(AppTab.visible(budgets: false, walletEmpty: true) == [.wallet, .settings])
        #expect(AppTab.visible(budgets: true, walletEmpty: true) == [.wallet, .settings])
        #expect(RootTab.showsSearch(walletEmpty: true) == false)
        #expect(RootTab.showsSearch(walletEmpty: false) == true)
    }

    /// Still loading isn't empty: the tabs stay while the first sync runs.
    @Test func theWalletIsOnlyEmptyOnceLoaded() {
        #expect(AppTab.walletIsEmpty(cardCount: 0, firstLoad: false) == true)
        #expect(AppTab.walletIsEmpty(cardCount: 0, firstLoad: true) == false)
        #expect(AppTab.walletIsEmpty(cardCount: 2, firstLoad: false) == false)
    }
}
