import Foundation
import Testing
@testable import Moneta

struct BannerMeshTests {
    @Test func cornersAndEdgesStayPinned() {
        for t in stride(from: 0.0, to: 60, by: 3.7) {
            let p = BannerMesh.points(at: t)
            #expect(p.count == 9)
            #expect(p[0] == [0, 0] && p[2] == [1, 0] && p[6] == [0, 1] && p[8] == [1, 1])
            #expect(p[1].y == 0 && p[3].x == 0 && p[5].x == 1 && p[7].y == 1)
        }
    }

    @Test func centerDriftsGentlyWithinAmplitude() {
        let resting = BannerMesh.points(at: nil)[4]
        var moved = false
        for t in stride(from: 0.0, to: 60, by: 0.5) {
            let c = BannerMesh.points(at: t)[4]
            #expect(abs(c.x - resting.x) <= BannerMesh.amplitude + 0.0001)
            #expect(abs(c.y - resting.y) <= BannerMesh.amplitude + 0.0001)
            if c != resting { moved = true }
        }
        #expect(moved)
    }

    @Test func fullCycleTakesAtLeastTwentySeconds() {
        #expect(BannerMesh.period >= 20)
        let a = BannerMesh.points(at: 3), b = BannerMesh.points(at: 3 + BannerMesh.period)
        for (p, q) in zip(a, b) { #expect(abs(p.x - q.x) < 0.0001 && abs(p.y - q.y) < 0.0001) }
    }

    @Test func noTimeMeansStillPoints() {
        #expect(BannerMesh.points(at: nil) == BannerMesh.points(at: nil))
        #expect(BannerMesh.points(at: nil)[4] == [0.5, 0.5])
    }

    @Test func eachHealthHasItsOwnNineColors() {
        let palettes = [BudgetHealth.onTrack, .spendingFast, .over].map(BannerPalette.hexes(for:))
        #expect(palettes.allSatisfy { $0.count == 9 })
        #expect(Set(palettes.map { $0.joined() }).count == 3)
    }
}
