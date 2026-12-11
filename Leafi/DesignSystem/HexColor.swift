import SwiftUI

/// An sRGB color from a hex string such as "#2557E6".
struct HexColor: Hashable, Sendable {
    let red: Int, green: Int, blue: Int

    init(red: Int, green: Int, blue: Int) {
        self.red = red; self.green = green; self.blue = blue
    }

    init?(_ hex: String) {
        let utf8 = hex.utf8
        var i = utf8.startIndex
        if i < utf8.endIndex && utf8[i] == 35 { utf8.formIndex(after: &i) } // '#'
        var value = 0
        var count = 0
        while i < utf8.endIndex {
            let b = utf8[i]
            let nibble: Int
            if b >= 48 && b <= 57 { nibble = Int(b - 48) }
            else if b >= 65 && b <= 70 { nibble = Int(b - 55) }
            else if b >= 97 && b <= 102 { nibble = Int(b - 87) }
            else { return nil }
            value = (value << 4) | nibble
            count += 1
            if count > 6 { return nil }
            utf8.formIndex(after: &i)
        }
        guard count == 6 else { return nil }
        self.init(red: (value >> 16) & 0xFF, green: (value >> 8) & 0xFF, blue: value & 0xFF)
    }

    private static let linearLUT: [Double] = (0...255).map { c in
        let v = Double(c) / 255
        return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }

    /// WCAG relative luminance, 0 (black) to 1 (white).
    var luminance: Double {
        0.2126 * Self.linearLUT[min(255, max(0, red))]
            + 0.7152 * Self.linearLUT[min(255, max(0, green))]
            + 0.0722 * Self.linearLUT[min(255, max(0, blue))]
    }

    /// V-14: luminance above 0.45 means dark text reads better.
    var isLight: Bool { luminance > 0.45 }

    /// WCAG contrast ratio of white text on this color (V-11 needs 3:1 for large text).
    var contrastWithWhite: Double { 1.05 / (luminance + 0.05) }

    var color: Color { Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255) }
}

extension HexColor {
    /// "#RRGGBB" for a color picked in the color picker (sRGB, opacity ignored).
    static func hexString(from color: Color) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(1, max(0, v)) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}

extension Color {
    /// A color from hex, or `fallback` when the string isn't valid.
    init(hex: String, fallback: Color = .gray) {
        self = HexColor(hex)?.color ?? fallback
    }
}
