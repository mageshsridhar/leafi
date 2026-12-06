import SwiftUI

import UIKit

@main
struct LeafiApp: App {
    @State private var model = LeafiApp.makeModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if DesignGallery.isRequested { DesignGallery() }
                else if SampleSeeder.isRequested { RootView() } // screenshots skip the lock
                else { LockGate { RootView() } }
                #else
                LockGate { RootView() }
                #endif
            }
            .environment(model)
            // No scroll bars anywhere (lists, forms, sheets included: they inherit this).
            .scrollIndicators(.hidden)
            .preferredColorScheme(model.settings.theme.colorScheme)
            .onChange(of: model.settings.backgroundRefresh) { _, on in BackgroundRefresh.reschedule(enabled: on) }
        }
        .onChange(of: phase) { _, new in
            if new == .background { BackgroundRefresh.reschedule(enabled: model.settings.backgroundRefresh) }
            // Started on temporary storage (say, launched in the background while locked)? Switch
            // to the real store now that the app is in front, and sync it.
            if new == .active, model.reopenRealStoreIfNeeded() { Task { await model.refresh() } }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
            await runBackgroundRefresh()
        }
    }

    /// S-6, S-7: skip while locked; a cancelled task leaves the store unchanged (sync applies all-or-nothing).
    @MainActor private func runBackgroundRefresh() async {
        BackgroundRefresh.reschedule(enabled: model.settings.backgroundRefresh)
        guard BackgroundRefresh.shouldRun(enabled: model.settings.backgroundRefresh,
                                          protectedDataAvailable: UIApplication.shared.isProtectedDataAvailable,
                                          usingFallbackStore: model.isUsingFallbackStore) else { return }
        await model.refresh()
    }

    @MainActor private static func makeModel() -> AppModel {
        let settings = AppSettings()
        #if DEBUG
        if SampleSeeder.isRequested {
            let model = try! AppModel(settings: settings, secrets: KeychainStore(), inMemory: true)
            try? SampleSeeder.seed(model.context, today: LocalDate(.now, calendar: .current))
            return model
        }
        // `-EmptyData`: a blank in-memory store, to see the app before any card is added without
        // touching the real one.
        if ProcessInfo.processInfo.arguments.contains("-EmptyData") {
            return try! AppModel(settings: settings, secrets: KeychainStore(), inMemory: true)
        }
        #endif
        do {
            return try AppModel(settings: settings, secrets: KeychainStore())
        } catch {
            // The store couldn't open (for example the phone is locked during a background launch).
            // Fall back to temporary storage for now; the app switches to the real store as soon as
            // it can, and won't link or sync until then, so nothing is lost.
            return try! AppModel(settings: settings, secrets: KeychainStore(), inMemory: true, fallback: true)
        }
    }
}

extension AppTheme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
