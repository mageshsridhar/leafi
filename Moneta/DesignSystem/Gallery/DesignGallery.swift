#if DEBUG
import SwiftUI

/// Debug-only page showing design system pieces, for PR screenshots.
/// Launch with the `-DesignGallery` argument.
struct DesignGallery: View {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-DesignGallery") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Cards").font(.title2.bold())
                ForEach(SampleData.cards) { card in
                    CardFace(card: card, bankLogo: nil, spent: SampleData.spent[card.id] ?? 0, monthName: "Nov")
                }
                Text("Merchant logos with card badges").font(.title2.bold())
                HStack(spacing: 18) {
                    ForEach(SampleData.cards) { card in
                        MerchantLogo(name: card.bankName, logoURL: nil, category: .foodAndDrink, cardColorHex: card.colorHex)
                    }
                    MerchantLogo(name: "Trader Joe's", logoURL: nil, category: .foodAndDrink, size: 64, cardColorHex: SampleData.cards[0].colorHex)
                }
            }
            .padding(Theme.gutter)
        }
        .background(Theme.background)
    }
}
#endif
