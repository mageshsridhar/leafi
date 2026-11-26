import Foundation
import Testing
@testable import Moneta

/// Card text must reach WCAG AA for normal text (4.5:1), including the dimmer captions.
struct CardContrastTests {
    private func luminance(_ c: (Double, Double, Double)) -> Double {
        func lin(_ x: Double) -> Double { let v = x / 255; return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.0) + 0.7152 * lin(c.1) + 0.0722 * lin(c.2)
    }
    private func ratio(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    @Test(arguments: CardColor.presets)
    func presetTextAndCaptionsPass(_ hex: String) {
        let style = CardStyle(hex: hex)
        let bg = HexColor(hex)!, card = (Double(bg.red), Double(bg.green), Double(bg.blue))
        let text: Double = style.usesDarkText ? 18 : 255
        let a = CardStyle.captionOpacity
        let caption = (text * a + card.0 * (1 - a), text * a + card.1 * (1 - a), text * a + card.2 * (1 - a))
        #expect(ratio((text, text, text), card) >= 4.5, "\(hex) text")
        #expect(ratio(caption, card) >= 4.5, "\(hex) caption")
    }

    /// The glass sheen lightens the top-left corner, right where the card's name sits.
    @Test(arguments: CardColor.presets)
    func textStillPassesUnderTheSheen(_ hex: String) {
        let style = CardStyle(hex: hex)
        let base = HexColor(hex)!, s = CardSurface.sheenPeak(usesDarkText: style.usesDarkText)
        let card = (255 * s + Double(base.red) * (1 - s), 255 * s + Double(base.green) * (1 - s), 255 * s + Double(base.blue) * (1 - s))
        let text: Double = style.usesDarkText ? 18 : 255
        let a = CardStyle.captionOpacity
        let caption = (text * a + card.0 * (1 - a), text * a + card.1 * (1 - a), text * a + card.2 * (1 - a))
        #expect(ratio((text, text, text), card) >= 4.5, "\(hex) text")
        #expect(ratio(caption, card) >= 4.5, "\(hex) caption")
    }

    @Test func textColorIsWhicheverReadsBetter() {
        #expect(CardStyle(hex: "#FF4D5E").usesDarkText)   // coral: dark text 5.8:1 vs white ~3:1
        #expect(!CardStyle(hex: "#1D1D20").usesDarkText)
        #expect(CardStyle(hex: "#FFFFFF").usesDarkText)
    }
}
