import SwiftUI

/// Colors for the soft health glow behind the Wallet header (a tint, never a fill).
enum AmbientPalette {
    struct Stop: Equatable { let hex: String; let opacity: Double }

    /// 3×3 mesh colors, row by row. Corners are clear so the glow melts into the background.
    static func stops(for health: BudgetHealth) -> [Stop] {
        let (a, b) = hues(health)
        return [
            Stop(hex: a, opacity: 0), Stop(hex: a, opacity: 0.42), Stop(hex: b, opacity: 0),
            Stop(hex: b, opacity: 0.30), Stop(hex: a, opacity: 0.36), Stop(hex: b, opacity: 0.40),
            Stop(hex: a, opacity: 0), Stop(hex: b, opacity: 0.22), Stop(hex: a, opacity: 0),
        ]
    }

    /// Main hue (center) and companion hue per health.
    private static func hues(_ health: BudgetHealth) -> (String, String) {
        switch health {
        case .onTrack: ("#0E9F6E", "#34D399")
        case .spendingFast: ("#D97706", "#FBBF24")
        case .over: ("#DC2626", "#F87171")
        }
    }

    /// Solid health color for small marks such as the summary ring.
    static func accent(for health: BudgetHealth) -> Color { Color(hex: hues(health).0) }
}

/// The slowly drifting health glow (B): same motion rules as the banner (V-7 to V-10).
struct AmbientGlow: View {
    let health: BudgetHealth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVisible = false

    var body: some View {
        let animate = !reduceMotion && isVisible && scenePhase == .active
        TimelineView(.animation(paused: !animate)) { context in
            MeshGradient(width: 3, height: 3,
                         points: BannerMesh.points(at: animate ? context.date.timeIntervalSinceReferenceDate : nil),
                         colors: AmbientPalette.stops(for: health).map { Color(hex: $0.hex).opacity($0.opacity) })
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: health)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityHidden(true)
    }
}
