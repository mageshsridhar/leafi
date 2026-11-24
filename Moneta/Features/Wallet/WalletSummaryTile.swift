import Charts
import SwiftUI

/// The Wallet's summary (C): month spending and budget status side by side on one tile.
/// The health color comes from the glow behind it.
struct WalletSummaryTile: View {
    let spent: Decimal
    let month: MonthKey
    /// Nil when there are no budgets; then only spending is shown.
    let totals: BudgetTotals?
    let curve: SpendingCurve
    var health: BudgetHealth = .onTrack

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                column(title: "Spent in \(month.name)", value: MoneyFormat.amount(spent < 0 ? -spent : spent))
                if let totals {
                    Rectangle().fill(Theme.separator).frame(width: 1).padding(.vertical, 2)
                    column(title: WalletHeader.budgetTitle(left: totals.left), value: WalletHeader.budgetAmount(left: totals.left))
                }
            }
            chart
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
    }

    /// Running spending this month (filled) against last month (dashed).
    private var chart: some View {
        let color = AmbientPalette.accent(for: health)
        return VStack(alignment: .leading, spacing: 4) {
            Chart {
                ForEach(curve.lastMonth, id: \.day) { p in
                    LineMark(x: .value("Day", p.day), y: .value("Spent", NSDecimalNumber(decimal: p.total).doubleValue), series: .value("Month", "last"))
                        .foregroundStyle(Theme.secondaryText.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                }
                ForEach(curve.thisMonth, id: \.day) { p in
                    AreaMark(x: .value("Day", p.day), y: .value("Spent", NSDecimalNumber(decimal: p.total).doubleValue))
                        .foregroundStyle(LinearGradient(colors: [color.opacity(0.28), color.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Day", p.day), y: .value("Spent", NSDecimalNumber(decimal: p.total).doubleValue), series: .value("Month", "this"))
                        .foregroundStyle(color)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
                if let last = curve.thisMonth.last {
                    PointMark(x: .value("Day", last.day), y: .value("Spent", NSDecimalNumber(decimal: last.total).doubleValue))
                        .foregroundStyle(color).symbolSize(36)
                }
            }
            .chartXScale(domain: 1...max(curve.daysInMonth, curve.lastMonth.count))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 64)
            HStack(spacing: 12) {
                legend(color: color, dashed: false, text: month.shortName)
                legend(color: Theme.secondaryText.opacity(0.6), dashed: true, text: month.previous.shortName)
            }
            .font(.caption2).foregroundStyle(Theme.secondaryText)
        }
        .accessibilityHidden(true)
    }

    private func legend(color: Color, dashed: Bool, text: String) -> some View {
        HStack(spacing: 5) {
            Capsule().stroke(color, style: StrokeStyle(lineWidth: 2, dash: dashed ? [2, 2] : [])).frame(width: 12, height: 0.5)
            Text(text)
        }
    }

    private func column(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
            Text(value).font(.title3.bold()).monospacedDigit().foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
