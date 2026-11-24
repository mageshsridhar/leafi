import SwiftUI

/// The Wallet's summary (C): month spending and budget status side by side on one tile.
/// The health color comes from the glow behind it.
struct WalletSummaryTile: View {
    let spent: Decimal
    let month: MonthKey
    /// Nil when there are no budgets; then only spending is shown.
    let totals: BudgetTotals?

    var body: some View {
        HStack(spacing: 14) {
            column(title: "Spent in \(month.name)", value: MoneyFormat.amount(spent < 0 ? -spent : spent))
            if let totals {
                Rectangle().fill(Theme.separator).frame(width: 1).padding(.vertical, 2)
                column(title: WalletHeader.budgetTitle(left: totals.left), value: WalletHeader.budgetAmount(left: totals.left))
            }
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(Theme.accent.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
    }

    private func column(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
            Text(value).font(.title3.bold()).monospacedDigit().foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
