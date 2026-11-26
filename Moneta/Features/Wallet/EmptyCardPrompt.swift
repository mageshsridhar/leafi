import SwiftUI

/// The Wallet before any card is added: a card-shaped invitation to link one, inside a dashed,
/// padded outline (a slot waiting for a card). The caller makes the whole thing one button.
struct EmptyCardPrompt: View {
    /// A real card colour, so the prompt reads as "your card goes here".
    private static let style = CardStyle(hex: "#2563EB")
    private static let inset: CGFloat = 10

    var body: some View {
        let style = Self.style
        VStack(alignment: .leading) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "building.columns")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .foregroundStyle(style.logoForeground)
                    .background(style.logoBackground, in: RoundedRectangle(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Add your first card").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.5)
                    Text("Link a bank account").font(.caption).opacity(CardStyle.captionOpacity).lineLimit(1).minimumScaleFactor(0.5)
                }
            }
            Spacer(minLength: 0)
            HStack {
                Text("•••• ••••").font(.footnote.monospaced()).opacity(CardStyle.captionOpacity)
                Spacer()
                RoundedRectangle(cornerRadius: 5)
                    .fill(LinearGradient(colors: [Color(hex: "#F3D27A"), Color(hex: "#B8913A")], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 24)
            }
        }
        .foregroundStyle(style.foreground)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)   // a card keeps its shape
        .padding(18)
        .frame(maxWidth: .infinity)
        .aspectRatio(CardFace.aspectRatio, contentMode: .fit)
        // A large, faded plus across the middle of the card: the tap target says what it does.
        .background(alignment: .center) {
            Image(systemName: "plus")
                .font(.system(size: 72, weight: .light))
                .foregroundStyle(style.foreground.opacity(0.25))
                .accessibilityHidden(true)
        }
        .background(style.fill, in: CardShape())
        .padding(Self.inset)
        // Corners concentric with the card's, so the outline runs parallel to it.
        .overlay {
            CardShape(outset: Self.inset)
                .strokeBorder(Theme.secondaryText, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Link a bank account")
        .accessibilityHint("Adds your first card")
        .accessibilityAddTraits(.isButton)
    }
}
