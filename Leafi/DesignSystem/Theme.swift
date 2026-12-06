import SwiftUI
import UIKit

/// Shared colors (V-1, V-3). Every screen uses these instead of literal colors (E-7).
enum Theme {
    /// Blue accent. Light and dark values keep text and white-on-accent buttons at 4.5:1
    /// (AccentContrastTests enforces it).
    static let accentLightHex = "#2563EB"
    static let accentDarkHex = "#60A5FA"
    static let backgroundLightHex = "#F2F2F7"
    /// Text colors, each at least 4.5:1 on the background and surface of its mode
    /// (AccentContrastTests enforces it).
    static let secondaryTextLightHex = "#6C6C70"
    static let secondaryTextDarkHex = "#8D8D93"
    static let positiveLightHex = "#1E7F3E"
    static let positiveDarkHex = "#30D158"
    static let negativeLightHex = "#C9302C"
    static let negativeDarkHex = "#FF6B5B"
    static let accent = dynamic(light: 0x2563EB, dark: 0x60A5FA)
    static let background = dynamic(light: 0xF2F2F7, dark: 0x000000)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let track = dynamic(light: 0xEEEEF2, dark: 0x2C2C2E)
    static let separator = dynamic(light: 0xECECF0, dark: 0x2C2C2E)
    static let secondaryText = dynamic(light: secondaryTextLightHex, dark: secondaryTextDarkHex)
    static let positive = dynamic(light: positiveLightHex, dark: positiveDarkHex)
    static let negative = dynamic(light: negativeLightHex, dark: negativeDarkHex)

    static let cornerRadius: CGFloat = 16
    static let tileRadius: CGFloat = 22
    static let gutter: CGFloat = 16

    /// Category colors used by icons, bars and charts.
    static func color(for category: CategoryID) -> Color {
        Color(hex: categoryHex[category] ?? "#8E8E93")
    }

    private static let categoryHex: [CategoryID: String] = [
        .foodAndDrink: "#3FA34D", .generalMerchandise: "#9B5DE5", .transportation: "#3A7BE2", .travel: "#00A3C4",
        .entertainment: "#E8B730", .rentAndUtilities: "#2FB3C0", .generalServices: "#7A7AF0", .personalCare: "#E85D9B",
        .medical: "#E5484D", .homeImprovement: "#B07D48", .bankFees: "#8E8E93", .governmentAndNonProfit: "#5C8A6E",
        .income: "#2FAE57", .other: "#8E8E93",
    ]

    private static func dynamic(light: String, dark: String) -> Color {
        dynamic(light: Int(light.dropFirst(), radix: 16) ?? 0, dark: Int(dark.dropFirst(), radix: 16) ?? 0)
    }

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }
}
