import SwiftUI

/// A card in its solid color (V-12, V-15). Used by the Wallet stack and Card detail.
struct CardFace: View {
    let card: Card
    let bankLogo: Data?
    let spent: Decimal
    let monthName: String
    var showsSpending = true

    /// Real payment cards are 85.60 × 53.98 mm (ISO/IEC 7810 ID-1), a 1.586:1 ratio.
    nonisolated static let aspectRatio: CGFloat = 1.586
    nonisolated static func height(forWidth width: CGFloat) -> CGFloat { width / aspectRatio }
    /// Real cards have 3.18 mm corners on an 85.60 mm width, so the radius scales with the card.
    nonisolated static func cornerRadius(forWidth width: CGFloat) -> CGFloat { width * 3.18 / 85.60 }

    private static let chipGradient = LinearGradient(
        colors: [Color(hex: "#F3D27A"), Color(hex: "#B8913A")],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    var body: some View {
        let style = CardStyle(hex: card.colorHex)
        let caption = SpendText.cardCaption(spent, month: monthName)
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
                    .fill(Self.chipGradient)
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
        .modifier(CardSurface(style: style, shadow: true))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(card.name), \(card.bankName), \(caption.0) \(caption.1)")
    }
}

/// The bank's logo, or its initials on a contrasting square.
struct BankLogo: View {
    let bankName: String
    let logo: Data?
    let style: CardStyle

    private static let imageCache: NSCache<NSData, UIImage> = {
        let c = NSCache<NSData, UIImage>()
        c.countLimit = 64
        return c
    }()

    private static func decoded(_ data: Data) -> UIImage? {
        let key = data as NSData
        if let hit = imageCache.object(forKey: key) { return hit }
        guard let image = UIImage(data: data) else { return nil }
        imageCache.setObject(image, forKey: key)
        return image
    }

    var body: some View {
        Group {
            if let logo, let image = Self.decoded(logo) {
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

/// A card's surface: its solid colour, finished like glass. A bright rim where light catches the
/// edge, a soft sheen or shade across it, and a fine fixed grain.
struct CardSurface: ViewModifier {
    let style: CardStyle
    var shadow = false

    /// How much white the sheen adds at the top-left corner, where the card's name sits. Lightening
    /// helps dark text but costs white text contrast, so white-text cards get none there and are
    /// shaded toward the bottom-right instead (CardContrastTests checks every preset).
    static func sheenPeak(usesDarkText: Bool) -> Double { usesDarkText ? 0.16 : 0 }

    func body(content: Content) -> some View {
        let light = style.needsOutline
        content
            .background {
                ZStack {
                    CardShape()
                        .fill(style.fill)
                        .shadow(color: shadow ? .black.opacity(light ? 0.12 : 0.25) : .clear, radius: shadow ? 12 : 0, y: shadow ? -4 : 0)
                    CardShape().fill(LinearGradient(stops: [
                        .init(color: .white.opacity(Self.sheenPeak(usesDarkText: style.usesDarkText)), location: 0),
                        .init(color: .white.opacity(0), location: 0.45),
                        .init(color: .black.opacity(light ? 0.03 : 0.10), location: 1),
                    ], startPoint: .topLeading, endPoint: .bottomTrailing))
                    CardGrain().opacity(light ? 0.035 : 0.06).blendMode(.overlay).clipShape(CardShape())
                }
            }
            .overlay {
                CardShape().strokeBorder(LinearGradient(stops: [
                    .init(color: light ? .black.opacity(0.10) : .white.opacity(0.55), location: 0),
                    .init(color: light ? .black.opacity(0.05) : .white.opacity(0.12), location: 0.5),
                    .init(color: light ? .black.opacity(0.12) : .white.opacity(0.30), location: 1),
                ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
    }
}

/// A fixed, fine grain: pre-rendered once into a small tileable bitmap so rendering a card costs
/// a single tiled texture draw instead of ~13,700 per-dot Path fills + an offscreen Metal buffer.
private struct CardGrain: View {
    private static let tile: UIImage = {
        let side = 128
        let pixelCount = side * side
        var bytes = [UInt8](repeating: 0, count: pixelCount * 4)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        @inline(__always) func next() -> UInt64 {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return seed >> 32
        }
        // Roughly 1/6 density matching the original `width * height / 6` grain coverage.
        for _ in 0..<(pixelCount / 3) {
            let x = Int(next()) % side
            let y = Int(next()) % side
            let offset = (y * side + x) * 4
            let c: UInt8 = (next() & 1) == 0 ? 255 : 0
            bytes[offset] = c
            bytes[offset + 1] = c
            bytes[offset + 2] = c
            bytes[offset + 3] = 255
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        let cgImage: CGImage? = bytes.withUnsafeMutableBytes { ptr in
            guard let ctx = CGContext(data: ptr.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                      bytesPerRow: side * 4, space: colorSpace, bitmapInfo: bitmapInfo.rawValue)
            else { return nil }
            return ctx.makeImage()
        }
        return cgImage.map { UIImage(cgImage: $0, scale: 2, orientation: .up) } ?? UIImage()
    }()

    var body: some View {
        Image(uiImage: Self.tile)
            .resizable(resizingMode: .tile)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
