import SwiftUI

/// A tiny card in the card's color (V-16), shown on merchant logos.
struct MiniCardBadge: View {
    let colorHex: String
    var width: CGFloat = 22
    @Environment(\.colorScheme) private var scheme

    enum Outline { case dark, light }

    /// Pale cards always get a dark hairline; near-black cards get a light one in dark mode,
    /// where they would otherwise vanish into the surface.
    static func outline(for hex: String, darkMode: Bool) -> Outline? {
        guard let c = HexColor(hex) else { return nil }
        if c.isLight { return .dark }
        let brightest = max(c.red, c.green, c.blue)
        return darkMode && brightest < 60 ? .light : nil
    }

    var body: some View {
        let style = CardStyle(hex: colorHex)
        let outline = Self.outline(for: colorHex, darkMode: scheme == .dark)
        RoundedRectangle(cornerRadius: width / 6)
            .fill(style.fill)
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color(hex: "#D9B45A"))
                    .frame(width: width * 0.22, height: width * 0.16)
                    .padding(.leading, width * 0.14).padding(.top, width * 0.2)
            }
            .overlay {
                if let outline {
                    RoundedRectangle(cornerRadius: width / 6)
                        .strokeBorder(outline == .dark ? Color.black.opacity(0.25) : Color.white.opacity(0.35), lineWidth: 0.5)
                }
            }
            .frame(width: width, height: width * 0.64)
            .padding(2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: width / 6 + 2))
            .accessibilityHidden(true)
    }
}

/// A merchant's logo (Plaid's, cached by the system) or its initial, with an optional card badge.
struct MerchantLogo: View {
    let name: String
    let logoURL: URL?
    var category: CategoryID = .other
    var size: CGFloat = 36
    var cardColorHex: String?
    @Environment(\.redactionReasons) private var redaction

    var body: some View {
        logo
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.28))
            .overlay(alignment: .bottomTrailing) {
                if let cardColorHex, !redaction.contains(.placeholder) {
                    MiniCardBadge(colorHex: cardColorHex, width: size > 50 ? 32 : 22).offset(x: 6, y: 4)
                }
            }
    }

    @ViewBuilder private var logo: some View {
        if redaction.contains(.placeholder) {
            Theme.track
        } else if let logoURL {
            AsyncImage(url: logoURL) { phase in
                if let image = phase.image { image.resizable().scaledToFill() } else { initial }
            }
        } else {
            initial
        }
    }

    private var initial: some View {
        Text(name.first.map { String($0).uppercased() } ?? "?")
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.color(for: category))
    }
}
