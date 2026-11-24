import Foundation
import Testing
@testable import Moneta

@MainActor
struct BackgroundRefreshTests {
    final class FakeScheduler: RefreshScheduling, @unchecked Sendable {
        var submitted: [Date] = []
        var cancelled = 0
        func submit(earliest: Date) throws { submitted.append(earliest) }
        func cancelAll() { cancelled += 1 }
    }

    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func runsOnlyWhenEnabledUnlockedAndOnTheRealStore() {
        #expect(BackgroundRefresh.shouldRun(enabled: true, protectedDataAvailable: true, usingFallbackStore: false))
        #expect(!BackgroundRefresh.shouldRun(enabled: false, protectedDataAvailable: true, usingFallbackStore: false))
        #expect(!BackgroundRefresh.shouldRun(enabled: true, protectedDataAvailable: false, usingFallbackStore: false))
        #expect(!BackgroundRefresh.shouldRun(enabled: true, protectedDataAvailable: true, usingFallbackStore: true))
    }

    @Test func schedulesAboutAnHourAheadWhenEnabled() {
        let scheduler = FakeScheduler()
        BackgroundRefresh.reschedule(enabled: true, now: now, scheduler: scheduler)
        #expect(scheduler.submitted == [now.addingTimeInterval(BackgroundRefresh.interval)])
    }

    @Test func turningItOffCancelsScheduledWork() {
        let scheduler = FakeScheduler()
        BackgroundRefresh.reschedule(enabled: false, now: now, scheduler: scheduler)
        #expect(scheduler.submitted.isEmpty && scheduler.cancelled == 1)
    }

    @Test func identifierMatchesInfoPlist() {
        let ids = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String]
        #expect(ids == [BackgroundRefresh.taskID])
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
        #expect(modes == ["fetch"])
    }
}
