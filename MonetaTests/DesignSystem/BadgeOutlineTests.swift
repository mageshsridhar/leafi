import Testing
@testable import Moneta

struct BadgeOutlineTests {
    @Test func paleCardsGetADarkHairlineInAnyMode() {
        #expect(MiniCardBadge.outline(for: "#FFFFFF", darkMode: false) == .dark)
        #expect(MiniCardBadge.outline(for: "#FFFFFF", darkMode: true) == .dark)
    }

    @Test func veryDarkCardsGetALightHairlineInDarkMode() {
        #expect(MiniCardBadge.outline(for: "#1D1D20", darkMode: true) == .light)
        #expect(MiniCardBadge.outline(for: "#1D1D20", darkMode: false) == nil)
    }

    @Test func colorfulCardsNeedNoOutline() {
        #expect(MiniCardBadge.outline(for: "#2557E6", darkMode: true) == nil)
        #expect(MiniCardBadge.outline(for: "#FF4D5E", darkMode: false) == nil)
    }
}
