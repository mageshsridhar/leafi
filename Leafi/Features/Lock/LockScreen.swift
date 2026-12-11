import SwiftUI

/// Shown while locked, and as a plain cover in the app switcher (SEC-3).
struct LockScreen: View {
    let showsUnlock: Bool
    var onUnlock: () -> Void = {}

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Theme.secondaryText)
                Text(AppInfo.displayName).font(.title2.bold())
                if showsUnlock {
                    Button("Unlock", action: onUnlock).buttonStyle(.borderedProminent).tint(Theme.accent)
                }
            }
        }
    }
}

/// Covers the app when locked or not active, and asks to unlock when the app becomes active.
struct LockGate<Content: View>: View {
    @Environment(AppModel.self) private var app
    @Environment(\.scenePhase) private var phase
    @State private var lock: AppLock?
    @State private var hasUnlockedOnce = false
    @ViewBuilder let content: Content

    var body: some View {
        let locked = lock?.isLocked ?? LockPolicy.isActive(requireFaceID: app.settings.requireFaceID)
        ZStack {
            // Defer mounting RootView/WalletView until initial unlock so hidden animations & syncs
            // don't compete with Face ID on cold launch; once unlocked, keep it mounted behind the cover.
            if hasUnlockedOnce || !locked {
                content
            }
            if let lock, lock.isLocked {
                LockScreen(showsUnlock: phase == .active) { Task { await lock.unlock() } }
            } else if phase != .active {
                LockScreen(showsUnlock: false)
            }
        }
        .onAppear {
            if lock == nil {
                let initial = AppLock(required: LockPolicy.isActive(requireFaceID: app.settings.requireFaceID))
                lock = initial
                if !initial.isLocked { hasUnlockedOnce = true }
            }
        }
        .onChange(of: lock?.isLocked ?? true) { _, isLocked in
            if !isLocked { hasUnlockedOnce = true }
        }
        .onChange(of: phase) { _, new in
            guard let lock else { return }
            switch new {
            case .background: lock.didEnterBackground()
            case .active:
                if lock.willEnterForeground(required: LockPolicy.isActive(requireFaceID: app.settings.requireFaceID)) { Task { await lock.unlock() } }
            default: break
            }
        }
        .task {
            if let lock, lock.isLocked { await lock.unlock() }
        }
    }
}
