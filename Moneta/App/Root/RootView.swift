import SwiftUI

/// The three tabs (N-1).
enum AppTab: String, CaseIterable, Identifiable {
    case wallet, budgets, analytics
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .wallet: "wallet.bifold"
        case .budgets: "chart.pie"
        case .analytics: "chart.bar"
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: AppTab = .wallet

    var body: some View {
        TabView(selection: $tab) {
            ForEach(AppTab.allCases) { tab in
                screen(for: tab)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab)
            }
        }
        .tint(Theme.accent)
        .task { await model.refresh() }
    }

    @ViewBuilder private func screen(for tab: AppTab) -> some View {
        switch tab {
        case .wallet:
            WalletView()
        case .budgets:
            BudgetsView()
        case .analytics:
            AnalyticsView()
        }
    }
}
