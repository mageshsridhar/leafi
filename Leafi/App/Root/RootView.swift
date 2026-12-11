import SwiftUI

/// The tabs (N-1). Budgets shows only when `Features.budgets` is on. Before the first card is
/// added, only the Wallet (to add one) and Settings show.
enum AppTab: String, CaseIterable, Identifiable {
    case wallet, budgets, analytics, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    static func visible(budgets: Bool, walletEmpty: Bool) -> [AppTab] {
        if walletEmpty { return [.wallet, .settings] }
        return allCases.filter { budgets || $0 != .budgets }
    }

    /// No cards once the first load has finished (while it runs, the Wallet shows placeholders).
    static func walletIsEmpty(cardCount: Int, firstLoad: Bool) -> Bool { cardCount == 0 && !firstLoad }
    var symbol: String {
        switch self {
        case .wallet: "wallet.bifold"
        case .budgets: "chart.pie"
        case .analytics: "chart.bar"
        case .settings: "gearshape"
        }
    }
}

/// A tab in the bar: one of the app's screens, or the search button that sits apart from them.
enum RootTab: Hashable {
    case app(AppTab)
    case search

    /// Nothing to search before the first card is added.
    static func showsSearch(walletEmpty: Bool) -> Bool { !walletEmpty }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: RootTab = .app(.wallet)
    @State private var query = ""
    @State private var addingAccount = false
    /// Keeps the Home tab's summary & cards collapsed while Search is active so dismissing Search
    /// with the `X` button smoothly animates them back down instead of snapping into place.
    @State private var homeCollapsedForSearch = false

    var body: some View {
        let _ = model.revision
        // Short-circuit while `isFirstLoad` is true and use O(1) `cardCount()` so RootView never
        // fetches all transactions just to decide whether the tab bar is empty.
        let walletEmpty = model.isFirstLoad ? false : AppTab.walletIsEmpty(cardCount: model.cardCount(), firstLoad: false)
        TabView(selection: $tab) {
            ForEach(AppTab.visible(budgets: Features.budgets, walletEmpty: walletEmpty)) { tab in
                Tab(tab.title, systemImage: tab.symbol, value: RootTab.app(tab)) { screen(for: tab) }
            }
            // The system search tab: its own glass button in the tab bar, and a glass search field
            // above the keyboard. It searches the Wallet's transactions.
            if RootTab.showsSearch(walletEmpty: walletEmpty) {
                Tab(value: RootTab.search, role: .search) {
                    WalletView(searchText: $query, onAddAccount: openAddAccount)
                }
            }
        }
        // If the last card goes while another tab is showing, that tab is gone: back to the Wallet.
        .onChange(of: walletEmpty) { _, empty in if empty { tab = .app(.wallet) } }
        .onChange(of: tab) { old, new in
            if old == .app(.wallet), new == .search {
                // Prepare Home offscreen at the collapsed Search layout so returning from Search
                // starts at the exact same visual state and animates back smoothly.
                homeCollapsedForSearch = true
            } else if new != .search {
                homeCollapsedForSearch = false
            }
        }
        // On the TabView itself, so iOS sets search apart in the tab bar and turns it into the
        // glass search field above the keyboard.
        .searchable(text: $query, prompt: Text("Starbucks, 12.50, dinner"))
        // Choosing the search tab goes straight to typing, as in Apple's apps.
        .tabViewSearchActivation(.searchTabSelection)
        .tint(Theme.accent)
        .task { await model.refresh() }
        .sheet(isPresented: $addingAccount) { AddAccountSheet().presentationDetents([.medium, .large]) }
    }

    private func openAddAccount() { addingAccount = true }

    @ViewBuilder private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .wallet:
            WalletView(externalCollapsed: homeCollapsedForSearch, isActiveTab: self.tab == .app(.wallet), onAddAccount: openAddAccount)
        case .budgets:
            BudgetsView()
        case .analytics:
            AnalyticsView()
        case .settings:
            SettingsView(showsDone: false)
        }
    }
}
