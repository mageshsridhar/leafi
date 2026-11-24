import CoreGraphics

/// Where the gradient banner stops being solid, and how it fades into the background.
enum BannerLayout {
    /// How far into the front card the banner stays solid before fading.
    static let frontCardShare: CGFloat = 0.3
    /// Gap below the search bar before the banner fades.
    static let searchPadding: CGFloat = 12
    static let defaultFade: CGFloat = 140
    static let searchFade: CGFloat = 56

    /// Wallet: solid behind every card strip and into the front card, so it grows with the stack.
    static func walletSolidEnd(stackTop: CGFloat, cardCount: Int, stripOffset: CGFloat) -> CGFloat {
        stackTop + stripOffset * CGFloat(max(cardCount - 1, 0)) + CardFace.height * frontCardShare
    }

    /// While searching, the banner only reaches the search bar.
    static func searchSolidEnd(searchBarBottom: CGFloat) -> CGFloat { searchBarBottom + searchPadding }

    struct Stop: Equatable { let location: CGFloat; let opacity: Double }

    /// Mask stops for a banner drawn `overscroll` points above the screen top: solid down to
    /// `solidEnd`, then an eased fade to clear over `fade` points.
    static func fadeStops(solidEnd: CGFloat, fade: CGFloat, overscroll: CGFloat) -> [Stop] {
        let total = overscroll + solidEnd + fade
        let start = (overscroll + solidEnd) / total
        let eased = [0.25, 0.5, 0.75].map { t in Stop(location: start + (1 - start) * t, opacity: pow(1 - t, 1.6)) }
        return [Stop(location: 0, opacity: 1), Stop(location: start, opacity: 1)] + eased + [Stop(location: 1, opacity: 0)]
    }
}
