import SwiftUI

/// The Wallet's summary: this month's spending, one bar split by category, and the three
/// largest categories with their share (option C).
struct WalletSummaryTile: View {
    let spent: Decimal
    let month: MonthKey
    let breakdown: [Spending.Slice]
    let topShares: [WalletModel.Share]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Spent in \(month.name)").font(.caption).foregroundStyle(Theme.secondaryText).lineLimit(1)
                    Text(MoneyFormat.amount(spent < 0 ? -spent : spent)).font(.title3.bold()).monospacedDigit()
                        .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer()
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
            }
            if !breakdown.isEmpty {
                SegmentedBar(segments: breakdown.map { .init(color: Theme.color(for: $0.category), weight: NSDecimalNumber(decimal: $0.amount).doubleValue) })
                    .padding(.top, 12)
                // Three categories when they fit on one line, otherwise the top two.
                ViewThatFits(in: .horizontal) {
                    legend(topShares)
                    legend(Array(topShares.prefix(2)))
                }
                .padding(.top, 8)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        .accessibilityElement(children: .combine)
    }

    private func legend(_ shares: [WalletModel.Share]) -> some View {
        HStack(spacing: 12) {
            ForEach(shares, id: \.self) { share in
                HStack(spacing: 5) {
                    Circle().fill(Theme.color(for: share.category)).frame(width: 7, height: 7)
                    Text(share.category.displayName).foregroundStyle(.primary)
                    Text("\(share.percent)%").foregroundStyle(Theme.secondaryText).monospacedDigit()
                }
                .font(.caption)
                .fixedSize()
            }
        }
    }
}
