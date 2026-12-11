import SwiftUI

/// How a card color is drawn: solid fill, readable text, and an outline for light colors (V-12, V-14).
struct CardStyle: Equatable {
    let hex: String
    let fill: Color
    let usesDarkText: Bool
    /// Pale cards (white, cream) get a hairline so they don't melt into light backgrounds.
    let needsOutline: Bool
    let maxChannel: Int

    /// Secondary card text (bank, "spent in", digits). High enough to keep 4.5:1 on every preset.
    static let captionOpacity: Double = 0.85

    init(hex: String) {
        let parsed: HexColor
        if let valid = HexColor(hex) {
            parsed = valid
            self.hex = hex
        } else {
            parsed = HexColor(CardColor.presets[0])!
            self.hex = CardColor.presets[0]
        }
        self.fill = Color(red: Double(parsed.red) / 255, green: Double(parsed.green) / 255, blue: Double(parsed.blue) / 255)
        // V-14: use whichever text color reads better, so mid-bright colors like coral get dark text.
        let l = parsed.luminance
        usesDarkText = (l + 0.05) / (Self.darkTextLuminance + 0.05) > 1.05 / (l + 0.05)
        needsOutline = l > 0.45
        maxChannel = max(parsed.red, parsed.green, parsed.blue)
    }

    private static let darkTextLuminance = 0.006  // Color(white: 0.07)
    var foreground: Color { usesDarkText ? Color(white: 0.07) : .white }
    var logoBackground: Color { usesDarkText ? Color(white: 0.07) : .white.opacity(0.92) }
    var logoForeground: Color { usesDarkText ? .white : Color(white: 0.07) }

    static func initials(for bankName: String) -> String {
        let letters = bankName.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}
