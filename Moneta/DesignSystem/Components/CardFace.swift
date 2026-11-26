import SwiftUI

/// A card in its solid color (V-12, V-15). Used by the Wallet stack and Card detail.
struct CardFace: View {
    let card: Card
    let bankLogo: Data?
    let spent: Decimal
    let monthName: String
    var showsSpending = true

    /// Real payment cards are 85.60 × 53.98 mm (ISO/IEC 7810 ID-1), a 1.586:1 ratio.
    static let aspectRatio: CGFloat = 1.586
    static func height(forWidth width: CGFloat) -> CGFloat { width / aspectRatio }
    /// Real cards have 3.18 mm corners on an 85.60 mm width, so the radius scales with the card.
    static func cornerRadius(forWidth width: CGFloat) -> CGFloat { width * 3.18 / 85.60 }

    private var style: CardStyle { CardStyle(hex: card.colorHex) }

    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .top) {
                BankLogo(bankName: card.bankName, logo: bankLogo, style: style)
                VStack(alignment: .leading, spacing: 1) {
                    // One line each, shrinking rather than cutting off: the card's height is fixed, and
                    // the stack only shows these top lines.
                    Text(card.name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(card.bankName).font(.caption).opacity(CardStyle.captionOpacity).lineLimit(1).minimumScaleFactor(0.5)
                }
                Spacer()
                if showsSpending {
                VStack(alignment: .trailing, spacing: 1) {
                    let caption = SpendText.cardCaption(spent, month: monthName)
                    Text(caption.0).font(.subheadline.weight(.semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                    Text(caption.1).font(.caption).opacity(CardStyle.captionOpacity).lineLimit(1).minimumScaleFactor(0.5)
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
        // A card keeps its real-world shape, so its text stops growing at AX2 and shrinks to fit
        // past that instead of being cut off.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(18)
        .frame(maxWidth: .infinity)
        .aspectRatio(Self.aspectRatio, contentMode: .fit)
        .background(style.fill, in: CardShape())
        .overlay {
            if style.needsOutline { CardShape().strokeBorder(.black.opacity(0.14), lineWidth: 0.5) }
        }
        .shadow(color: .black.opacity(style.needsOutline ? 0.12 : 0.25), radius: 12, y: -4)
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

/// A card's outline, rounded like a real card at whatever size it's drawn. `outset` is for an
/// outline drawn that far outside a card (the empty Wallet's dashed slot): its corners stay
/// concentric with the card's.
struct CardShape: InsettableShape {
    var outset: CGFloat = 0
    private var insetAmount: CGFloat = 0

    init(outset: CGFloat = 0) { self.outset = outset }

    func path(in rect: CGRect) -> Path {
        let radius = CardFace.cornerRadius(forWidth: rect.width - outset * 2) + outset - insetAmount
        return RoundedRectangle(cornerRadius: max(radius, 0), style: .continuous)
            .path(in: rect.insetBy(dx: insetAmount, dy: insetAmount))
    }

    func inset(by amount: CGFloat) -> CardShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}
