import SwiftUI
import Testing
@testable import Moneta

struct CardStyleTests {
    @Test func darkCardsUseWhiteTextAndNoOutline() {
        let style = CardStyle(hex: "#1D1D20")
        #expect(style.usesDarkText == false)
        #expect(style.needsOutline == false)
    }

    @Test func lightCardsUseDarkTextAndAnOutline() {
        let style = CardStyle(hex: "#FFFFFF")
        #expect(style.usesDarkText)
        #expect(style.needsOutline)
    }

    @Test func invalidColorsFallBackToTheFirstPreset() {
        #expect(CardStyle(hex: "nope").hex == CardColor.presets[0])
    }

    @Test func initialsComeFromTheBankName() {
        #expect(CardStyle.initials(for: "First Bank") == "FB")
        #expect(CardStyle.initials(for: "Northline") == "N")
        #expect(CardStyle.initials(for: "") == "?")
    }
}
