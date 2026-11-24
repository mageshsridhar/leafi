import Charts
import SwiftUI

/// Running spending this month (filled, health color) against last month (dashed).
/// Built for the Wallet summary and saved for the Analytics tab; not used yet.
struct SpendingCurveChart: View {
    let curve: SpendingCurve
    let month: MonthKey
    var health: BudgetHealth = .onTrack

    var body: some View {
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

}
