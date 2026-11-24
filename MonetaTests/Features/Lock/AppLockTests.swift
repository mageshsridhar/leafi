import Foundation
import Testing
@testable import Moneta

@MainActor
struct AppLockTests {
    final class FakeAuth: DeviceAuthenticating, @unchecked Sendable {
        var result = true
        var calls = 0
        func authenticate(reason: String) async -> Bool { calls += 1; return result }
    }

    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func locksOnLaunchOnlyWhenRequired() {
        #expect(AppLock(required: true, auth: FakeAuth()).isLocked)
        #expect(!AppLock(required: false, auth: FakeAuth()).isLocked)
    }

    @Test func unlocksWhenAuthenticationSucceeds() async {
        let auth = FakeAuth()
        let lock = AppLock(required: true, auth: auth)
        await lock.unlock()
        #expect(!lock.isLocked && auth.calls == 1)
    }

    @Test func staysLockedWhenAuthenticationFails() async {
        let auth = FakeAuth(); auth.result = false
        let lock = AppLock(required: true, auth: auth)
        await lock.unlock()
        #expect(lock.isLocked)
    }

    @Test func relocksAfterMoreThanSixtySecondsAway() {
        let lock = AppLock(required: true, auth: FakeAuth(), startLocked: false)
        lock.didEnterBackground(at: now)
        lock.willEnterForeground(at: now.addingTimeInterval(59), required: true)
        #expect(!lock.isLocked)
        lock.didEnterBackground(at: now)
        lock.willEnterForeground(at: now.addingTimeInterval(61), required: true)
        #expect(lock.isLocked)
    }

    @Test func returningFromADialogDoesNotAskAgain() {
        let lock = AppLock(required: true, auth: FakeAuth())
        // No background in between (e.g. the Face ID sheet itself), so nothing to re-ask.
        #expect(lock.willEnterForeground(at: now, required: true) == false)
    }

    @Test func neverRelocksWhenTurnedOff() {
        let lock = AppLock(required: false, auth: FakeAuth())
        lock.didEnterBackground(at: now)
        lock.willEnterForeground(at: now.addingTimeInterval(600), required: false)
        #expect(!lock.isLocked)
    }
}
