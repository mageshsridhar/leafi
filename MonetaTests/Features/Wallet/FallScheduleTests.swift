import Testing
@testable import Moneta

/// The scene schedules falls a few seconds ahead by walking the list in order, so the schedule has
/// to stay in start order, within its length limits, and only name leaves that exist.
struct FallScheduleTests {
    @Test func fallsAreInStartOrder() {
        let starts = FallSchedule.falls.map(\.start)
        #expect(starts == starts.sorted())
    }

    @Test func fallsStayWithinTheirLimits() {
        for fall in FallSchedule.falls {
            #expect(fall.duration > 0 && fall.duration <= FallSchedule.longestFall)
            #expect(NatureArt.looseLeaves.indices.contains(fall.leaf))
        }
    }

    @Test func theFirstLeafFallsSoonAfterTheWalletAppears() {
        #expect(FallSchedule.falls.first?.start == 3.5)
    }
}
