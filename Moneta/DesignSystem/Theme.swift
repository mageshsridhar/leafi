import SwiftUI
import UIKit

/// Shared colors (V-1, V-3). Every screen uses these instead of literal colors (E-7).
enum Theme {
    /// Light mode is darker than the first mockups (#FF5B2E) so orange text and white-on-orange
    /// buttons pass 4.5:1. AccentContrastTests enforces it.
    static let accentLightHex = "#C2410C"
    static let accentDarkHex = "#FF6A3D"
    static let backgroundLightHex = "#F2F2F7"
    static let accent = dynamic(light: 0xC2410C, dark: 0xFF6A3D)
    static let background = dynamic(light: 0xF2F2F7, dark: 0x000000)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let track = dynamic(light: 0xEEEEF2, dark: 0x2C2C2E)
    static let separator = dynamic(light: 0xECECF0, dark: 0x2C2C2E)
    static let secondaryText = dynamic(light: 0x8A8A8E, dark: 0x8D8D93)
    static let positive = dynamic(light: 0x2FAE57, dark: 0x30D158)
    static let negative = dynamic(light: 0xE5484D, dark: 0xFF6B5B)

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

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(UIColor { traits in
            let v = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }
}
