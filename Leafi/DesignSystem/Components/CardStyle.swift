import SwiftUI

/// How a card color is drawn: solid fill, readable text, and an outline for light colors (V-12, V-14).
struct CardStyle: Equatable {
    let hex: String
    let usesDarkText: Bool
    /// Pale cards (white, cream) get a hairline so they don't melt into light backgrounds.
    let needsOutline: Bool

    /// Secondary card text (bank, "spent in", digits). High enough to keep 4.5:1 on every preset.
    static let captionOpacity: Double = 0.85

    init(hex: String) {
        let parsed = HexColor(hex) ?? HexColor(CardColor.presets[0])!
        self.hex = HexColor(hex) == nil ? CardColor.presets[0] : hex
        // V-14: use whichever text color reads better, so mid-bright colors like coral get dark text.
        let l = Self.luminance(parsed)
        usesDarkText = (l + 0.05) / (Self.darkTextLuminance + 0.05) > 1.05 / (l + 0.05)
        needsOutline = parsed.isLight
    }

    private static let darkTextLuminance = 0.006  // Color(white: 0.07)

    private static func luminance(_ c: HexColor) -> Double {
        func lin(_ v: Int) -> Double { let x = Double(v) / 255; return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.red) + 0.7152 * lin(c.green) + 0.0722 * lin(c.blue)
    }
    var fill: Color { Color(hex: hex) }
    var foreground: Color { usesDarkText ? Color(white: 0.07) : .white }
    var logoBackground: Color { usesDarkText ? Color(white: 0.07) : .white.opacity(0.92) }
    var logoForeground: Color { usesDarkText ? .white : Color(white: 0.07) }

    static func initials(for bankName: String) -> String {
        let letters = bankName.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}
