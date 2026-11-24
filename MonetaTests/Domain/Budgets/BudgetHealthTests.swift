import Foundation
import Testing
@testable import Moneta

/// BR-6: over if spent > available; spending fast if spent > pace × 1.05; otherwise on track.
struct BudgetHealthTests {
    @Test func onTrackWhenAtOrBelowPace() {
        #expect(BudgetHealth(spent: 400, available: 600, pace: 400) == .onTrack)
        #expect(BudgetHealth(spent: 0, available: 600, pace: 400) == .onTrack)
    }

    @Test func onTrackWithinFivePercentOverPace() {
        #expect(BudgetHealth(spent: 420, available: 600, pace: 400) == .onTrack)
    }

    @Test func spendingFastBeyondFivePercentOverPace() {
        #expect(BudgetHealth(spent: 421, available: 600, pace: 400) == .spendingFast)
    }

    @Test func overWhenSpentExceedsAvailable() {
        #expect(BudgetHealth(spent: 268, available: 250, pace: 192) == .over)
    }

    @Test func exactlyAvailableIsNotOver() {
        #expect(BudgetHealth(spent: 250, available: 250, pace: 250) == .onTrack)
    }

    @Test func negativeAvailableFromRolloverIsOverOnceAnythingIsSpent() {
        #expect(BudgetHealth(spent: 1, available: -20, pace: -10) == .over)
    }
}
