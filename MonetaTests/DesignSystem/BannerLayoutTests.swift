import CoreGraphics
import Testing
@testable import Moneta

struct BannerLayoutTests {
    @Test func walletBannerGrowsWithTheCardStack() {
        let three = BannerLayout.walletSolidEnd(stackTop: 200, cardCount: 3, stripOffset: 52)
        let five = BannerLayout.walletSolidEnd(stackTop: 200, cardCount: 5, stripOffset: 52)
        #expect(five - three == 104)
        // Solid until partway into the front card, then it fades.
        #expect(three == 200 + 104 + CardFace.height * BannerLayout.frontCardShare)
    }

    @Test func searchBannerEndsAtTheSearchBar() {
        #expect(BannerLayout.searchSolidEnd(searchBarBottom: 120) == 120 + BannerLayout.searchPadding)
    }

    @Test func fadeRunsFromSolidToClear() {
        let stops = BannerLayout.fadeStops(solidEnd: 300, fade: 100, overscroll: 400)
        #expect(stops.first?.location == 0 && stops.first?.opacity == 1)
        #expect(abs(stops[1].location - 700.0 / 800) < 0.0001 && stops[1].opacity == 1)
        #expect(stops.last?.location == 1 && stops.last?.opacity == 0)
        #expect(zip(stops, stops.dropFirst()).allSatisfy { $0.location <= $1.location && $0.opacity >= $1.opacity })
    }
}
