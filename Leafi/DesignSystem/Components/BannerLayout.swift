import CoreGraphics

/// Where the gradient banner stops being solid, and how it fades into the background.
enum BannerLayout {
    /// How far into the front card the banner stays solid before fading.
    static let frontCardShare: CGFloat = 0.3
    static let defaultFade: CGFloat = 140

    /// Wallet: solid behind every card strip and into the front card, so it grows with the stack.
    static func walletSolidEnd(stackTop: CGFloat, cardCount: Int, stripOffset: CGFloat, cardHeight: CGFloat) -> CGFloat {
        stackTop + stripOffset * CGFloat(max(cardCount - 1, 0)) + cardHeight * frontCardShare
    }

    /// Heights of the mask's solid block (from `overscroll` above the screen) and its fade strip.
    static func maskSizes(solidEnd: CGFloat, fade: CGFloat, overscroll: CGFloat) -> (solid: CGFloat, fade: CGFloat) {
        (overscroll + solidEnd, fade)
    }

    struct Stop: Equatable { let location: CGFloat; let opacity: Double }

    /// The fade strip's gradient: eased from opaque to clear.
    static let fadeStops: [Stop] = [0, 0.25, 0.5, 0.75, 1].map { t in Stop(location: t, opacity: pow(1 - t, 1.6)) }
}
