import Testing
@testable import Moneta

struct AmbientGlowTests {
    @Test func glowIsSubtleAndClearAtTheEdges() {
        for health in [BudgetHealth.onTrack, .spendingFast, .over] {
            let stops = AmbientPalette.stops(for: health)
            #expect(stops.count == 9)
            #expect(stops.allSatisfy { $0.opacity <= 0.5 }, "glow must stay a tint, not a fill")
            // Corners fade to clear so it blends into the page background.
            #expect([0, 2, 6, 8].allSatisfy { stops[$0].opacity == 0 })
        }
    }

    @Test func eachHealthHasItsOwnHue() {
        let hues = [BudgetHealth.onTrack, .spendingFast, .over].map { AmbientPalette.stops(for: $0)[4].hex }
        #expect(Set(hues).count == 3)
    }
}

struct NeutralGlowTests {
    /// Without budgets the glow is a fixed blue tint, as subtle as the health glows.
    @Test func neutralGlowIsBlueSubtleAndClearAtTheEdges() {
        let stops = AmbientPalette.stops(for: nil)
        #expect(stops.count == 9)
        #expect(stops.allSatisfy { $0.opacity <= 0.5 })
        #expect([0, 2, 6, 8].allSatisfy { stops[$0].opacity == 0 })
        #expect(stops[4].hex == Theme.accentLightHex)
    }
}
