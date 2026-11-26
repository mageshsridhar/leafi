import Foundation
import Testing
@testable import Moneta

/// The nature scene's clock only runs while it animates, so pausing (a scroll, a card opening)
/// holds the scene still and resuming carries on from the same moment, with no jump.
@MainActor
struct SceneClockTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 1_000)

    @Test func countsOnlyWhileRunning() {
        let clock = SceneClock()
        #expect(clock.elapsed(at: t0) == 0)
        clock.set(running: true, at: t0)
        #expect(clock.elapsed(at: t0 + 5) == 5)
        clock.set(running: false, at: t0 + 5)
        #expect(clock.elapsed(at: t0 + 60) == 5)       // held while paused
        clock.set(running: true, at: t0 + 60)
        #expect(clock.elapsed(at: t0 + 62) == 7)       // carries on from where it stopped
    }

    @Test func repeatedCallsChangeNothing() {
        let clock = SceneClock()
        clock.set(running: true, at: t0)
        clock.set(running: true, at: t0 + 3)           // already running: keeps the first start
        #expect(clock.elapsed(at: t0 + 4) == 4)
        clock.set(running: false, at: t0 + 4)
        clock.set(running: false, at: t0 + 9)          // already paused: nothing more banked
        #expect(clock.elapsed(at: t0 + 20) == 4)
    }

    @Test func neverStartedStaysAtTheBeginning() {
        let clock = SceneClock()                        // Reduce Motion: the scene never runs
        clock.set(running: false, at: t0)
        #expect(clock.elapsed(at: t0 + 100) == 0)
    }
}
