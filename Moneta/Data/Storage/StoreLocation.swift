import Foundation
import SwiftData

/// Where the store lives on disk, and how it's protected.
enum StoreLocation {
    /// Application Support, where the app keeps its stores.
    static var defaultBase: URL { URL.applicationSupportDirectory }

    /// One store per Plaid environment, so sandbox and live data never mix (PL-2).
    static func storeURL(for environment: PlaidEnvironment, in base: URL = defaultBase) -> URL {
        base.appending(path: "Stores/\(environment.rawValue)/Moneta.store")
    }

    /// Opens the store for `environment`, creating its folder with Complete file protection
    /// (SEC-1) and excluded from iCloud and Finder backups (SEC-2).
    @MainActor
    static func openContainer(for environment: PlaidEnvironment, in base: URL = defaultBase,
                              protector: FileProtecting = CompleteFileProtection()) throws -> ModelContainer {
        let url = storeURL(for: environment, in: base)
        let folder = url.deletingLastPathComponent()
        try prepareFolder(folder, protector: protector)
        let container = try MonetaStore.container(at: url)
        protectFiles(in: folder, protector: protector)
        return container
    }

    private static func prepareFolder(_ folder: URL, protector: FileProtecting) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try protector.protect(folder)
        var folder = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }

    /// SQLite creates its files itself, so protect each one after opening too.
    private static func protectFiles(in folder: URL, protector: FileProtecting) {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path())) ?? [] {
            try? protector.protect(folder.appending(path: name))
        }
    }
}

/// Applies file protection to a file or folder.
protocol FileProtecting: Sendable {
    func protect(_ url: URL) throws
}

/// SEC-1: readable only while the phone is unlocked.
struct CompleteFileProtection: FileProtecting {
    func protect(_ url: URL) throws {
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path())
    }
}
