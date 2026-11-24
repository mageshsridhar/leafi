import Testing
@testable import Moneta

/// V-11: white banner text must reach WCAG AA for large text (3:1) on every banner color.
struct BannerContrastTests {
    @Test(arguments: [BudgetHealth.onTrack, .spendingFast, .over])
    func everyBannerColorSupportsWhiteText(_ health: BudgetHealth) {
        for hex in BannerPalette.hexes(for: health) {
            let ratio = HexColor(hex)!.contrastWithWhite
            #expect(ratio >= 3.0, "\(hex) is only \(ratio):1 with white")
        }
    }

    @Test func contrastMathMatchesKnownValues() {
        #expect(abs(HexColor("#000000")!.contrastWithWhite - 21) < 0.01)
        #expect(abs(HexColor("#FFFFFF")!.contrastWithWhite - 1) < 0.01)
        #expect(abs(HexColor("#767676")!.contrastWithWhite - 4.54) < 0.01)
    }
}
