import SwiftUI

/// The 3×3 mesh's points over time (V-7). Corners and edges stay pinned; inner points drift
/// gently. `nil` time gives the still layout used with Reduce Motion (V-9).
enum BannerMesh {
    static let amplitude: Float = 0.09
    /// One full drift cycle, in seconds (V-7: at least 20).
    static let period: Double = 24

    static func points(at time: Double?) -> [SIMD2<Float>] {
        let phase = Float((time ?? 0) / period * 2 * .pi)
        let a = time == nil ? 0 : amplitude
        func wobble(_ k: Float, _ shift: Float) -> Float { a * sin(k * phase + shift) }
        return [
            [0, 0], [0.5 + wobble(1, 0.4), 0], [1, 0],
            [0, 0.5 + wobble(1, 1.9)], [0.5 + wobble(1, 0.0), 0.5 + wobble(2, 1.2)], [1, 0.5 + wobble(1, 3.1)],
            [0, 1], [0.5 + wobble(1, 2.6), 1], [1, 1],
        ]
    }
}

/// Banner colors for each budget health (V-6): green, orange, red.
enum BannerPalette {
    static func hexes(for health: BudgetHealth) -> [String] {
        switch health {
        // Every color keeps white text at 3:1 or better (V-11); BannerContrastTests enforces it.
        case .onTrack: ["#0A7A5A", "#11916A", "#4C8F1F", "#00805F", "#13936B", "#3F8F2A", "#075C46", "#00805F", "#11916A"]
        case .spendingFast: ["#C2410C", "#D2580C", "#B8670A", "#D04A0A", "#D9630E", "#B9690A", "#A8380A", "#C2410C", "#D2580C"]
        case .over: ["#A3123B", "#C8243F", "#CC4A3A", "#B81D3C", "#D23A45", "#C2503D", "#8F0F33", "#A3123B", "#C8243F"]
        }
    }

    static func colors(for health: BudgetHealth) -> [Color] { hexes(for: health).map { Color(hex: $0) } }
}

/// The animated health-colored banner behind Wallet, Budgets, Analytics and Budget detail (V-5 to V-11).
struct GradientBanner: View {
    let health: BudgetHealth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVisible = false

    var body: some View {
        let animate = !reduceMotion && isVisible && scenePhase == .active
        // Full display rate (up to 120 Hz) so the drift is smooth.
        TimelineView(.animation(paused: !animate)) { context in
            MeshGradient(width: 3, height: 3,
                         points: BannerMesh.points(at: animate ? context.date.timeIntervalSinceReferenceDate : nil),
                         colors: BannerPalette.colors(for: health))
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: health)
        .overlay(Grain().opacity(0.10).blendMode(.overlay))
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityHidden(true)
    }
}

/// A fine dot texture that keeps large gradients from banding.
private struct Grain: View {
    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1, height: 1)), with: .color(.black))
                    x += 3
                }
                y += 3
            }
        }
    }
}

/// A money figure that rolls to new values (V-8).
struct RollingAmount: View {
    let value: Decimal
    var font: Font = .system(size: 56, weight: .semibold)

    var body: some View {
        let (dollars, cents) = MoneyFormat.parts(value)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(dollars).font(font).lineLimit(1).minimumScaleFactor(0.4)
            Text(cents).font(font).scaleEffect(0.45, anchor: .bottomLeading).opacity(0.7).fixedSize()
        }
        .monospacedDigit()
        .contentTransition(.numericText(value: NSDecimalNumber(decimal: value).doubleValue))
        .animation(.easeOut(duration: 0.7), value: value)
    }
}
