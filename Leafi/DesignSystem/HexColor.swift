import SwiftUI

/// An sRGB color from a hex string such as "#2557E6".
struct HexColor: Hashable, Sendable {
    let red: Int, green: Int, blue: Int

    init(red: Int, green: Int, blue: Int) {
        self.red = red; self.green = green; self.blue = blue
    }

    init?(_ hex: String) {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let value = Int(s, radix: 16) else { return nil }
        self.init(red: (value >> 16) & 0xFF, green: (value >> 8) & 0xFF, blue: value & 0xFF)
    }

    /// WCAG relative luminance, 0 (black) to 1 (white).
    var luminance: Double {
        func linear(_ c: Int) -> Double {
            let v = Double(c) / 255
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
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
