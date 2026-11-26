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
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)   // fixed-size circle
                    .foregroundStyle(Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(Theme.accent.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
            }
            if !breakdown.isEmpty {
                SegmentedBar(segments: breakdown.map { .init(color: Theme.color(for: $0.category), weight: NSDecimalNumber(decimal: $0.amount).doubleValue) })
                    .padding(.top, 12)
                // Three categories when they fit on one line, then two, then one; at the largest
                // text sizes they stack and wrap, so the tile never pushes the screen wider.
                ViewThatFits(in: .horizontal) {
                    legend(topShares)
                    legend(Array(topShares.prefix(2)))
                    legend(Array(topShares.prefix(1)))
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(topShares, id: \.self) { share in item(share) }
                    }
                }
                .padding(.top, 8)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
        .accessibilityElement(children: .combine)
    }

    private func legend(_ shares: [WalletModel.Share]) -> some View {
        HStack(spacing: 12) {
            ForEach(shares, id: \.self) { share in item(share).fixedSize() }
        }
    }

    private func item(_ share: WalletModel.Share) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Circle().fill(Theme.color(for: share.category)).frame(width: 7, height: 7)
            Text(share.category.displayName).foregroundStyle(.primary)
            Text("\(share.percent)%").foregroundStyle(Theme.secondaryText).monospacedDigit()
        }
        .font(.caption)
    }
}
