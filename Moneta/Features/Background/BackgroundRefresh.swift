import BackgroundTasks
import Foundation

/// Schedules background app refresh (E-9: tests use a fake).
protocol RefreshScheduling: Sendable {
    func submit(earliest: Date) throws
    func cancelAll()
}

struct SystemRefreshScheduler: RefreshScheduling {
    func submit(earliest: Date) throws {
        let request = BGAppRefreshTaskRequest(identifier: BackgroundRefresh.taskID)
        request.earliestBeginDate = earliest
        try BGTaskScheduler.shared.submit(request)
    }
    func cancelAll() { BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: BackgroundRefresh.taskID) }
}

/// S-1(c), S-6, S-7, ST-2. iOS decides when tasks actually run; this only asks.
enum BackgroundRefresh {
    static let taskID = "dev.moneta.app.refresh"
    static let interval: TimeInterval = 3600

    /// S-6: never touch the store while it's locked, and never sync into the in-memory fallback.
    static func shouldRun(enabled: Bool, protectedDataAvailable: Bool, usingFallbackStore: Bool) -> Bool {
        enabled && protectedDataAvailable && !usingFallbackStore
    }

    /// Asks for the next run, or cancels everything when the setting is off (ST-2).
    static func reschedule(enabled: Bool, now: Date = .now, scheduler: RefreshScheduling = SystemRefreshScheduler()) {
        guard enabled else { scheduler.cancelAll(); return }
        try? scheduler.submit(earliest: now.addingTimeInterval(interval))
    }
}
