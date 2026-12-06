import SwiftUI

/// A transaction in a list: merchant logo with card badge, name, detail line, amount (V-16, W-5).
struct TransactionRow: View {
    let transaction: CardTransaction
    let card: Card?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // At accessibility sizes there's no room beside the logo: stack everything, let the
                // text wrap and keep the amount whole on its own line.
                VStack(alignment: .leading, spacing: 6) {
                    logo
                    VStack(alignment: .leading, spacing: 3) { lines }
                    amount
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    logo
                    VStack(alignment: .leading, spacing: 3) { lines }.lineLimit(1)
                    Spacer(minLength: 8)
                    amount
                }
            }
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var logo: some View {
        MerchantLogo(name: transaction.merchantName, logoURL: transaction.logoURL,
                     category: transaction.category, size: 42, cardColorHex: card?.colorHex)
    }

    @ViewBuilder private var lines: some View {
        Text(transaction.merchantName).font(.subheadline.weight(.semibold))
        Text(detail).font(.footnote).foregroundStyle(Theme.secondaryText)
        Text(TransactionDateLine.text(date: transaction.date, time: transaction.time))
            .font(.caption).foregroundStyle(Theme.secondaryText).monospacedDigit()
    }

    private var amount: some View {
        HStack(spacing: 6) {
            Text(MoneyFormat.transaction(transaction.amount))
                .font(.subheadline.weight(.medium)).monospacedDigit().lineLimit(1).fixedSize()
                .foregroundStyle(transaction.amount < 0 ? Theme.positive : .primary)
            Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(Theme.secondaryText.opacity(0.6))
                .accessibilityHidden(true)
        }
    }

    private var detail: String {
        var parts = [transaction.category.displayName]
        if transaction.isPending { parts.append("Pending") }
        if let note = transaction.note { parts.append(note) }
        return parts.joined(separator: " · ")
    }
}

/// A rounded group of rows with hairline separators.
struct RowGroup<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { subviews in
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 { Divider().overlay(Theme.separator) }
                    subview
                }
            }
        }
        .padding(.horizontal, 16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }
}

/// Day header with net total.
struct SectionHeader: View {
    let title: String
    var trailing: String?
    var body: some View {
        HStack {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            if let trailing { Text(trailing).font(.subheadline).monospacedDigit().foregroundStyle(Theme.secondaryText) }
        }
        .padding(.horizontal, 4).padding(.top, 16).padding(.bottom, 6)
    }
}

/// A selectable filter pill (W-4). Looks compact, taps as 44 pt tall.
struct FilterPill: View {
    static let minHitHeight: CGFloat = TouchTarget.minimum

    let title: String
    let isSelected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.medium))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .foregroundStyle(isSelected ? Theme.background : .primary)
                .background(isSelected ? Color.primary : Theme.surface, in: Capsule())
                .frame(minWidth: TouchTarget.minimum, minHeight: Self.minHitHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A rounded tile for Analytics widgets (A-2).
struct WidgetTile<Content: View>: View {
    let title: String
    var dot: Color?
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let dot { Circle().fill(dot).frame(width: 8, height: 8) }
                Text(title).font(.caption.weight(.medium)).foregroundStyle(Theme.secondaryText)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.tileRadius))
    }
}

/// A progress bar with an optional pace tick (BU-3, BR-4).
struct ProgressBar: View {
    let fraction: Double
    var pace: Double?
    var color: Color = Theme.accent
    var track: Color = Theme.track
    var tick: Color = .primary
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(color).frame(width: geo.size.width * fraction)
                if let pace {
                    // BR-4 pace tick: solid and taller than the bar so it reads at a glance.
                    RoundedRectangle(cornerRadius: 1.5).fill(tick).frame(width: 3, height: height + 8)
                        .offset(x: geo.size.width * min(1, max(0, pace)) - 1.5)
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// E-15: shows a shimmering placeholder in the shape of the content while it loads.
struct Skeleton: ViewModifier {
    let isActive: Bool
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if isActive {
            content
                .redacted(reason: .placeholder)
                .overlay {
                    LinearGradient(colors: [.clear, .white.opacity(0.35), .clear], startPoint: .leading, endPoint: .trailing)
                        .offset(x: phase * 300)
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                }
                .mask { content.redacted(reason: .placeholder) }
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { phase = 1 }
                }
                .accessibilityLabel("Loading")
        } else {
            content
        }
    }
}

extension View {
    func skeleton(_ isActive: Bool) -> some View { modifier(Skeleton(isActive: isActive)) }
}

/// A bar split into colored parts by weight, e.g. spending by category.
struct SegmentedBar: View {
    struct Segment: Identifiable { let id = UUID(); let color: Color; let weight: Double }
    let segments: [Segment]
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            let total = max(segments.reduce(0) { $0 + $1.weight }, .leastNonzeroMagnitude)
            let gaps = CGFloat(max(segments.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(segments) { s in s.color.frame(width: (geo.size.width - gaps) * s.weight / total) }
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}
