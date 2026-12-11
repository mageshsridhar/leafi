import SwiftUI

/// Spending split by category: a segmented bar and the top four categories with amounts.
/// Used by Card detail and the Analytics header.
struct CategoryBreakdown: View {
    let slices: [Spending.Slice]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SegmentedBar(segments: slices.map { .init(id: $0.category.rawValue, color: Theme.color(for: $0.category), weight: NSDecimalNumber(decimal: $0.amount).doubleValue) })
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(slices.prefix(4), id: \.self) { slice in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.color(for: slice.category)).frame(width: 8, height: 8)
                        Text(slice.category.displayName).lineLimit(1)
                        Spacer()
                        Text(MoneyFormat.amount(slice.amount, cents: false)).foregroundStyle(Theme.secondaryText).monospacedDigit()
                    }
                    .font(.caption)
                }
            }
        }
    }
}
