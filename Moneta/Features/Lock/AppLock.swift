import Foundation
import LocalAuthentication
import Observation

/// Face ID with passcode fallback (E-9: tests use a fake).
protocol DeviceAuthenticating: Sendable {
    func authenticate(reason: String) async -> Bool
}

struct BiometricAuthenticator: DeviceAuthenticating {
    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        // `.deviceOwnerAuthentication` falls back to the passcode when Face ID isn't available or fails.
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

/// SEC-3: locked on launch and after more than 60 seconds in the background.
@MainActor @Observable
final class AppLock {
    static let gracePeriod: TimeInterval = 60

    private(set) var isLocked: Bool
    @ObservationIgnored private let auth: DeviceAuthenticating
    @ObservationIgnored private var backgroundedAt: Date?

    init(required: Bool, auth: DeviceAuthenticating = BiometricAuthenticator(), startLocked: Bool? = nil) {
        self.auth = auth
        isLocked = startLocked ?? required
    }

    func unlock() async {
        if await auth.authenticate(reason: "Unlock Moneta") { isLocked = false }
    }

    func didEnterBackground(at date: Date = .now) { backgroundedAt = date }

    /// Returns true when this return from the background locked the app, so the caller asks once.
    /// Coming back from a system dialog (inactive, not background) never re-locks or re-asks.
    @discardableResult
    func willEnterForeground(at date: Date = .now, required: Bool) -> Bool {
        defer { backgroundedAt = nil }
        guard required, let since = backgroundedAt, date.timeIntervalSince(since) > Self.gracePeriod else { return false }
        isLocked = true
        return true
    }
}
