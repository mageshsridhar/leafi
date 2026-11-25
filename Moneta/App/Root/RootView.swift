import SwiftUI

/// The tabs (N-1). Budgets shows only when `Features.budgets` is on.
enum AppTab: String, CaseIterable, Identifiable {
    case wallet, budgets, analytics, settings
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    static func visible(budgets: Bool) -> [AppTab] { allCases.filter { budgets || $0 != .budgets } }
    var symbol: String {
        switch self {
        case .wallet: "wallet.bifold"
        case .budgets: "chart.pie"
        case .analytics: "chart.bar"
        case .settings: "gearshape"
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .wallet
    @State private var addingAccount = false

    var body: some View {
        TabView(selection: $tab) {
            ForEach(AppTab.visible(budgets: Features.budgets)) { tab in
                screen(for: tab)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .tint(Theme.accent)
        .task { await model.refresh() }
        .sheet(isPresented: $addingAccount) { AddAccountSheet().presentationDetents([.medium, .large]) }
    }

    @ViewBuilder private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .wallet:
            WalletView(onAddAccount: { addingAccount = true })
        case .budgets:
            BudgetsView()
        case .analytics:
            AnalyticsView()
        case .settings:
            SettingsView(showsDone: false)
        }
    }
}
