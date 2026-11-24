import SwiftUI

/// How a card color is drawn: solid fill, readable text, and an outline for light colors (V-12, V-14).
struct CardStyle: Equatable {
    let hex: String
    let usesDarkText: Bool

    init(hex: String) {
        let parsed = HexColor(hex) ?? HexColor(CardColor.presets[0])!
        self.hex = HexColor(hex) == nil ? CardColor.presets[0] : hex
        usesDarkText = parsed.isLight
    }

    var needsOutline: Bool { usesDarkText }
    var fill: Color { Color(hex: hex) }
    var foreground: Color { usesDarkText ? Color(white: 0.07) : .white }
    var logoBackground: Color { usesDarkText ? Color(white: 0.07) : .white.opacity(0.92) }
    var logoForeground: Color { usesDarkText ? .white : Color(white: 0.07) }

    static func initials(for bankName: String) -> String {
        let letters = bankName.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}
