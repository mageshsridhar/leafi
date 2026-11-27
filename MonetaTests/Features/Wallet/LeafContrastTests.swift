import Testing
@testable import Moneta

/// The leaves are decoration, but they should still read as shapes against the sky behind them:
/// in both themes (day and night), every leaf colour reaches 3:1 against the top and
/// the middle of that theme's sky, where the branch sits.
struct LeafContrastTests {
    @Test(arguments: [NatureTheme.day, NatureTheme.night])
    func everyLeafStandsOutFromItsSky(_ theme: NatureTheme) {
        for sky in theme.sky.prefix(2) {
            for leaf in theme.leaves {
                let a = HexColor(leaf)!.luminance, b = HexColor(sky)!.luminance
                let ratio = (max(a, b) + 0.05) / (min(a, b) + 0.05)
                #expect(ratio >= 3.0, "\(theme.name): \(leaf) is only \(ratio):1 against \(sky)")
            }
        }
    }

    @Test func darkModeUsesANightTheme() {
        #expect(NatureTheme.current(.light) == .day)
        #expect(NatureTheme.current(.dark) == .night)
    }
}
