import SwiftUI

/// Colors for the soft glow behind the Wallet and Analytics headers (a tint, never a fill).
/// Nil health means budgets are off: a fixed blue tint.
enum AmbientPalette {
    struct Stop: Equatable { let hex: String; let opacity: Double }

    /// 3×3 mesh colors, row by row. Corners are clear so the glow melts into the background.
    static func stops(for health: BudgetHealth?) -> [Stop] {
        let (a, b) = hues(health)
        return [
            Stop(hex: a, opacity: 0), Stop(hex: a, opacity: 0.42), Stop(hex: b, opacity: 0),
            Stop(hex: b, opacity: 0.30), Stop(hex: a, opacity: 0.36), Stop(hex: b, opacity: 0.40),
            Stop(hex: a, opacity: 0), Stop(hex: b, opacity: 0.22), Stop(hex: a, opacity: 0),
        ]
    }

    /// Main hue (center) and companion hue per health.
    private static func hues(_ health: BudgetHealth?) -> (String, String) {
        switch health {
        case nil: (Theme.accentLightHex, Theme.accentDarkHex)
        case .onTrack: ("#0E9F6E", "#34D399")
        case .spendingFast: ("#D97706", "#FBBF24")
        case .over: ("#DC2626", "#F87171")
        }
    }

    /// Solid health color for small marks such as the summary ring.
    static func accent(for health: BudgetHealth?) -> Color { Color(hex: hues(health).0) }
}

/// The soft health glow (B). Static: it only cross-fades when health changes.
struct AmbientGlow: View {
    let health: BudgetHealth?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        MeshGradient(width: 3, height: 3, points: BannerMesh.points(at: nil),
                     colors: AmbientPalette.stops(for: health).map { Color(hex: $0.hex).opacity($0.opacity) })
            .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: health)
            .accessibilityHidden(true)
    }
}
