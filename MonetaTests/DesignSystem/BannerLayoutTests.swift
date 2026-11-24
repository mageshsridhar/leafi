import CoreGraphics
import Testing
@testable import Moneta

struct BannerLayoutTests {
    @Test func walletBannerGrowsWithTheCardStack() {
        let three = BannerLayout.walletSolidEnd(stackTop: 200, cardCount: 3, stripOffset: 52)
        let five = BannerLayout.walletSolidEnd(stackTop: 200, cardCount: 5, stripOffset: 52)
        #expect(five - three == 104)
        #expect(three == 200 + 104 + CardFace.height * BannerLayout.frontCardShare)
    }

    @Test func searchBannerEndsBelowTheResultsCaption() {
        #expect(BannerLayout.searchSolidEnd(captionBottom: 150) == 150 + BannerLayout.searchPadding)
        #expect(BannerLayout.searchPadding >= 12)
    }

    /// The fade is a fixed-height strip under a solid block, so a height change only moves
    /// frames (which animate smoothly) instead of recomputing gradient stops (which jump).
    @Test func maskIsSolidBlockPlusFixedFade() {
        let mask = BannerLayout.maskSizes(solidEnd: 300, fade: 100, overscroll: 400)
        #expect(mask.solid == 700 && mask.fade == 100)
    }

    @Test func fadeEasesOutToClear() {
        let stops = BannerLayout.fadeStops
        #expect(stops.first?.location == 0 && stops.first?.opacity == 1)
        #expect(stops.last?.location == 1 && stops.last?.opacity == 0)
        #expect(zip(stops, stops.dropFirst()).allSatisfy { $0.location < $1.location && $0.opacity >= $1.opacity })
    }
}
