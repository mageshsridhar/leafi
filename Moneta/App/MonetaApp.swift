import SwiftUI

@main
struct MonetaApp: App {
    @State private var model = MonetaApp.makeModel()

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
            .preferredColorScheme(model.settings.theme.colorScheme)
        }
    }

    @MainActor private static func makeModel() -> AppModel {
        let settings = AppSettings()
        #if DEBUG
        if SampleSeeder.isRequested {
            let model = try! AppModel(settings: settings, secrets: KeychainStore(), inMemory: true)
            try? SampleSeeder.seed(model.context, today: LocalDate(.now, calendar: .current))
            return model
        }
        #endif
        do {
            return try AppModel(settings: settings, secrets: KeychainStore())
        } catch {
            // The store couldn't open (for example the phone is locked during a background launch).
            // Fall back to memory so the app stays usable; nothing is lost on disk.
            return try! AppModel(settings: settings, secrets: KeychainStore(), inMemory: true)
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
