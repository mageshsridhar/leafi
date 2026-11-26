import CoreGraphics
import SwiftUI
import Testing
@testable import Moneta

struct CardGeometryTests {
    @Test func cardsUseTheRealCardRatio() {
        #expect(CardFace.aspectRatio == 1.586)
        #expect(abs(CardFace.height(forWidth: 370) - 370 / 1.586) < 0.001)
    }

    @Test func cornersMatchARealCard() {
        // ISO/IEC 7810 ID-1: 3.18 mm corners on an 85.60 mm card.
        #expect(abs(CardFace.cornerRadius(forWidth: 85.60) - 3.18) < 0.001)
        #expect(abs(CardFace.cornerRadius(forWidth: 370) - 370 * 3.18 / 85.60) < 0.001)
    }

    @Test func stackHeightUsesTheMeasuredCardHeight() {
        #expect(WalletModel.stackHeight(cardCount: 4, base: 52, cardHeight: 233) == CGFloat(52 * 3 + 233))
        #expect(WalletModel.stackHeight(cardCount: 0, base: 52, cardHeight: 233) == 0)
    }

    @Test func bannerEndUsesTheMeasuredCardHeight() {
        #expect(BannerLayout.walletSolidEnd(stackTop: 200, cardCount: 3, stripOffset: 52, cardHeight: 233) == 200 + 104 + 233 * BannerLayout.frontCardShare)
    }
}

struct PickedColorTests {
    @Test func pickedColorsBecomeHex() {
        #expect(HexColor.hexString(from: Color(red: 1, green: 0, blue: 0)) == "#FF0000")
        #expect(HexColor.hexString(from: Color(red: 0x25 / 255, green: 0x57 / 255, blue: 0xE6 / 255)) == "#2557E6")
    }
}
