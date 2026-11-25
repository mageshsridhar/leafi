import SwiftUI

/// A card in its solid color (V-12, V-15). Used by the Wallet stack and Card detail.
struct CardFace: View {
    let card: Card
    let bankLogo: Data?
    let spent: Decimal
    let monthName: String
    var showsSpending = true
    /// Off while a flying copy sits on top of the original, so the two shadows don't stack.
    var showsShadow = true

    /// Real payment cards are 85.60 × 53.98 mm (ISO/IEC 7810 ID-1), a 1.586:1 ratio.
    static let aspectRatio: CGFloat = 1.586
    static func height(forWidth width: CGFloat) -> CGFloat { width / aspectRatio }

    private var style: CardStyle { CardStyle(hex: card.colorHex) }

    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .top) {
                BankLogo(bankName: card.bankName, logo: bankLogo, style: style)
                VStack(alignment: .leading, spacing: 1) {
                    Text(card.name).font(.subheadline.weight(.semibold))
                    Text(card.bankName).font(.caption2).opacity(CardStyle.captionOpacity)
                }
                Spacer()
                if showsSpending {
                VStack(alignment: .trailing, spacing: 1) {
                    let caption = SpendText.cardCaption(spent, month: monthName)
                    Text(caption.0).font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    Text(caption.1).font(.caption2).opacity(CardStyle.captionOpacity)
                }
                }
            }
            Spacer()
            HStack {
                if let mask = card.mask {
                    Text("•••• \(mask)").font(.footnote.monospaced()).opacity(CardStyle.captionOpacity)
                }
                if card.needsAttention {
                    Label("Needs attention", systemImage: "exclamationmark.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.orange, in: Capsule()).foregroundStyle(.white)
                }
                Spacer()
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: [Color(hex: "#F3D27A"), Color(hex: "#B8913A")], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 24)
            }
        }
        .foregroundStyle(style.foreground)
        .padding(18)
        .frame(maxWidth: .infinity)
        .aspectRatio(Self.aspectRatio, contentMode: .fit)
        .background(style.fill, in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            if style.needsOutline { RoundedRectangle(cornerRadius: 18).strokeBorder(.black.opacity(0.14), lineWidth: 0.5) }
        }
        .shadow(color: .black.opacity(showsShadow ? (style.needsOutline ? 0.12 : 0.25) : 0), radius: 12, y: -4)
        // Switch at once: a fade would dim the shadow while the original's has already gone.
        .transaction(value: showsShadow) { $0.animation = nil }
        .accessibilityElement(children: .combine)
        .accessibilityLabel({ let c = SpendText.cardCaption(spent, month: monthName); return "\(card.name), \(card.bankName), \(c.0) \(c.1)" }())
    }
}

/// The bank's logo, or its initials on a contrasting square.
struct BankLogo: View {
    let bankName: String
    let logo: Data?
    let style: CardStyle

    var body: some View {
        Group {
            if let logo, let image = UIImage(data: logo) {
                Image(uiImage: image).resizable().scaledToFit().padding(3)
            } else {
                Text(CardStyle.initials(for: bankName)).font(.system(size: 10, weight: .bold))
            }
        }
        .frame(width: 26, height: 26)
        .foregroundStyle(style.logoForeground)
        .background(style.logoBackground, in: RoundedRectangle(cornerRadius: 7))
    }
}
