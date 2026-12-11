import Foundation
import SwiftData

/// Where the store lives on disk, and how it's protected.
enum StoreLocation {
    /// Application Support, where the app keeps its stores.
    static var defaultBase: URL { URL.applicationSupportDirectory }

    /// One store per Plaid environment, so sandbox and live data never mix (PL-2).
    static func storeURL(for environment: PlaidEnvironment, in base: URL = defaultBase) -> URL {
        base.appending(path: "Stores/\(environment.rawValue)/Leafi.store")
    }

    /// Opens the store for `environment`, creating its folder with Complete file protection
    /// (SEC-1) and excluded from iCloud and Finder backups (SEC-2).
    @MainActor
    static func openContainer(for environment: PlaidEnvironment, in base: URL = defaultBase,
                              protector: FileProtecting = CompleteFileProtection()) throws -> ModelContainer {
        let url = storeURL(for: environment, in: base)
        let folder = url.deletingLastPathComponent()
        try prepareFolder(folder, protector: protector)
        let container = try LeafiStore.container(at: url)
        protectFiles(in: folder, protector: protector)
        return container
    }

    private static func prepareFolder(_ folder: URL, protector: FileProtecting) throws {
        let fm = FileManager.default
        let path = CompleteFileProtection.fileSystemPath(folder)
        let existed = fm.fileExists(atPath: path)
        if !existed {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        if !existed || !isProtected(path) {
            try protector.protect(folder)
        }
        if (try? folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup) != true {
            var folder = folder
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
        }
    }

    /// SQLite creates its files itself, so protect each one after opening too.
    private static func protectFiles(in folder: URL, protector: FileProtecting) {
        let folderPath = CompleteFileProtection.fileSystemPath(folder)
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folderPath)) ?? [] {
            let fileURL = folder.appending(path: name)
            if !isProtected(CompleteFileProtection.fileSystemPath(fileURL)) {
                try? protector.protect(fileURL)
            }
        }
    }

    private static func isProtected(_ path: String) -> Bool {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        return (attrs?[.protectionKey] as? FileProtectionType) == .complete
    }
}

/// Applies file protection to a file or folder.
protocol FileProtecting: Sendable {
    func protect(_ url: URL) throws
}

/// SEC-1: readable only while the phone is unlocked.
struct CompleteFileProtection: FileProtecting {
    func protect(_ url: URL) throws {
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: Self.fileSystemPath(url))
    }

    /// The path as the file system knows it. `URL.path()` percent-encodes it ("Application%20Support"),
    /// which names a folder that doesn't exist; on a phone that made protecting the store fail.
    static func fileSystemPath(_ url: URL) -> String { url.path(percentEncoded: false) }
}
