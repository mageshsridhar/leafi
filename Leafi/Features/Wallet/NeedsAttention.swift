import SwiftUI

/// PL-7: tells you on Wallet when a bank stopped updating because it needs a new login.
struct NeedsAttention {
    let bankCount: Int
    let firstCard: Card

    init?(cards: [Card]) {
        let flagged = cards.filter(\.needsAttention)
        guard let first = flagged.first else { return nil }
        bankCount = Set(flagged.map(\.itemID)).count
        firstCard = first
    }

    var message: String {
        bankCount == 1 ? "1 bank needs you to log in again" : "\(bankCount) banks need you to log in again"
    }
}

/// Shown under the banner; "Fix" opens the card, where Reconnect is.
struct NeedsAttentionNotice: View {
    let notice: NeedsAttention
    let onFix: () -> Void
    var body: some View {
        Button(action: onFix) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
                Text(notice.message).font(.footnote.weight(.medium)).foregroundStyle(.primary)
                Spacer()
                Text("Fix").font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }
}
