import SwiftUI

/// The Wallet's summary: a small "Spent in {month}" label over this month's total, set large.
/// No tile behind it; it sits on the glow like the title.
struct WalletSummaryTile: View {
    let spent: Decimal
    let month: MonthKey

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Primary, not the secondary gray: on the glow the gray drops below 4.5:1. Size alone
            // keeps it the quieter of the two.
            Text("Spent in \(month.name)").font(.subheadline).foregroundStyle(.primary)
            Text(MoneyFormat.amount(spent < 0 ? -spent : spent))
                .font(.system(.largeTitle, weight: .bold)).monospacedDigit()
                .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
