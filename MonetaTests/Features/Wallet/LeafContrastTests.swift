import Testing
@testable import Moneta

/// The leaves are decoration, but they should still read as shapes against the sky behind them:
/// every blue in the palette reaches 3:1 against the sky's darkest point (its top).
struct LeafContrastTests {
    @Test(arguments: LeafArt.paletteHex)
    func everyLeafBlueStandsOutFromTheSky(_ hex: String) {
        let leaf = HexColor(hex)!.luminance
        let sky = HexColor(SkyGradientView.topHex)!.luminance
        let ratio = (max(leaf, sky) + 0.05) / (min(leaf, sky) + 0.05)
        #expect(ratio >= 3.0, "\(hex) is only \(ratio):1 against the sky")
    }
}
