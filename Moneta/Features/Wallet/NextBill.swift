import SwiftUI

/// A one-line preview of the next bill under the Wallet banner pill, so bills are visible
/// without opening the Recurring filter.
enum NextBill {
    static func text(from streams: [RecurringStream], today: LocalDate) -> String? {
        guard let s = Upcoming.next(1, from: streams, today: today).first, let date = s.predictedNextDate else { return nil }
        return "Next bill: \(s.merchantName) · \(Upcoming.shortDay(date, today: today)) · \(MoneyFormat.amount(s.lastAmount))"
    }
}

/// Tappable line that opens Recurring.
struct NextBillLine: View {
    let text: String
    var body: some View {
        NavigationLink(value: RecurringRoute()) {
            HStack(spacing: 4) {
                Image(systemName: "calendar")
                Text(text).lineLimit(1)
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(.white.opacity(0.9))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
