import SwiftUI

extension BudgetHealth {
    var label: String {
        switch self {
        case .onTrack: "on track"
        case .spendingFast: "spending fast"
        case .over: "over budget"
        }
    }
}

extension MonthKey {
    private static let names = ["January", "February", "March", "April", "May", "June",
                                "July", "August", "September", "October", "November", "December"]
    private static let shortNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                                     "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    var name: String { Self.names[month - 1] }
    var shortName: String { Self.shortNames[month - 1] }
}

/// The translucent pill used on banners ("● $445 left in budgets · on track").
struct GlassPill: View {
    let text: String
    /// Tighter padding when it shares a line with other text.
    var compact = false
    var body: some View {
        Text(text)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 9 : 12).padding(.vertical, compact ? 4 : 6)
            .background(.white.opacity(0.2), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
    }
}

/// Apple's minimum touch target.
enum TouchTarget {
    static let minimum: CGFloat = 44
}

/// The round look shared by banner buttons and menus.
struct BannerButtonLabel: View {
    let systemImage: String
    var onLight = false
    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            // The circle has a fixed size, so the glyph stops growing before it overflows it.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: BannerButton.visualSize, height: BannerButton.visualSize)
            .foregroundStyle(onLight ? Color.primary : .white)
            .background(onLight ? AnyShapeStyle(Theme.surface) : AnyShapeStyle(.white.opacity(0.22)), in: Circle())
            .frame(width: BannerButton.hitSize, height: BannerButton.hitSize)
            .contentShape(Rectangle())
    }
}

/// A round button on banners. Looks 40 pt, taps as 44 pt.
struct BannerButton: View {
    static let visualSize: CGFloat = 40
    static let hitSize: CGFloat = TouchTarget.minimum

    let systemImage: String?
    var text: String?
    let label: String
    /// On a plain or lightly tinted background: solid surface circle with dark icon.
    var onLight = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage { Image(systemName: systemImage) } else { Text(text ?? "") }
            }
            .font(.body.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(width: Self.visualSize, height: Self.visualSize)
            .foregroundStyle(onLight ? Color.primary : .white)
            .background(onLight ? AnyShapeStyle(Theme.surface) : AnyShapeStyle(.white.opacity(0.22)), in: Circle())
            .frame(width: Self.hitSize, height: Self.hitSize)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// Lays out content over a health banner at the top of a scrolling screen (V-5).
struct BannerScreen<Header: View, Content: View>: View {
    /// Coordinate space of the screen's content, for measuring where the banner should end.
    nonisolated static var space: String { "BannerScreen" }
    private static var overscroll: CGFloat { 400 }

    /// Nil when budgets are off; only the ambient glow supports that.
    let health: BudgetHealth?
    /// Where the banner stops being solid; it then fades into the background over `fade`.
    var bannerHeight: CGFloat = 300
    var fade: CGFloat = BannerLayout.defaultFade
    /// A soft health glow with dark text (Wallet) instead of the vivid banner with white text.
    var ambient = false
    /// Fades the glow out (the Wallet does while a card is open over it).
    var glowHidden = false
    /// False when the screen draws its own backdrop behind this one (the Wallet's nature scene):
    /// no glow and no page colour here, so it shows through.
    var backdrop = true
    /// How far the content has scrolled up from rest (negative while pulled down).
    var onScroll: ((CGFloat) -> Void)? = nil
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.foregroundStyle(ambient ? Color.primary : .white)
                content
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
            .coordinateSpace(.named(Self.space))
            .background(alignment: .top) {
                if backdrop {
                    let mask = BannerLayout.maskSizes(solidEnd: bannerHeight, fade: fade, overscroll: Self.overscroll)
                    Group {
                        if ambient { AmbientGlow(health: health) } else { GradientBanner(health: health ?? .onTrack) }
                    }
                    .frame(height: mask.solid + mask.fade)
                    .mask(alignment: .top) {
                        // A solid block plus a fixed fade strip: height changes just move frames,
                        // so they animate smoothly.
                        VStack(spacing: 0) {
                            Rectangle().frame(height: mask.solid)
                            LinearGradient(stops: BannerLayout.fadeStops.map { .init(color: .black.opacity($0.opacity), location: $0.location) },
                                           startPoint: .top, endPoint: .bottom)
                                .frame(height: mask.fade)
                        }
                    }
                    .padding(.horizontal, -Theme.gutter)
                    .offset(y: -Self.overscroll)
                    .opacity(glowHidden ? 0 : 1)
                    .animation(.smooth(duration: 0.45), value: bannerHeight)
                    .animation(.smooth(duration: 0.45), value: fade)
                }
            }
        }
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
            onScroll?(offset)
        }
        .background(backdrop ? Theme.background : .clear)
    }
}
