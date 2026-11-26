import Foundation
import Testing
@testable import Moneta

/// V-3 accent used as text and as a button fill must reach WCAG AA for normal text (4.5:1).
struct AccentContrastTests {
    private func luminance(_ hex: String) -> Double {
        let c = HexColor(hex)!
        func linear(_ v: Int) -> Double { let x = Double(v) / 255; return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
    }

    private func ratio(_ a: String, _ b: String) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    @Test func lightAccentReadsOnBackgroundAndSurface() {
        #expect(ratio(Theme.accentLightHex, Theme.backgroundLightHex) >= 4.5)
        #expect(ratio(Theme.accentLightHex, "#FFFFFF") >= 4.5)
    }

    @Test func darkAccentReadsOnBackgroundAndSurface() {
        #expect(ratio(Theme.accentDarkHex, "#000000") >= 4.5)
        #expect(ratio(Theme.accentDarkHex, "#1C1C1E") >= 4.5)
    }

    @Test func whiteButtonTextReadsOnLightAccent() {
        #expect(ratio("#FFFFFF", Theme.accentLightHex) >= 4.5)
    }

    /// Secondary text and the money colors are used as small text, so they need 4.5:1 too.
    @Test(arguments: [Theme.secondaryTextLightHex, Theme.positiveLightHex, Theme.negativeLightHex])
    func lightTextColorsRead(_ hex: String) {
        #expect(ratio(hex, Theme.backgroundLightHex) >= 4.5)
        #expect(ratio(hex, "#FFFFFF") >= 4.5)
    }

    @Test(arguments: [Theme.secondaryTextDarkHex, Theme.positiveDarkHex, Theme.negativeDarkHex])
    func darkTextColorsRead(_ hex: String) {
        #expect(ratio(hex, "#000000") >= 4.5)
        #expect(ratio(hex, "#1C1C1E") >= 4.5)
    }
}
