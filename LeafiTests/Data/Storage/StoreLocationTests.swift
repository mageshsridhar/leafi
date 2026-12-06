import Foundation
import SwiftData
import Testing
@testable import Leafi

@MainActor
struct StoreLocationTests {
    private func tempBase() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "leafi-base-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    @Test func eachPlaidModeHasItsOwnStore() {
        let base = URL(filePath: "/base", directoryHint: .isDirectory)
        #expect(StoreLocation.storeURL(for: .sandbox, in: base).path() == "/base/Stores/sandbox/Leafi.store")
        #expect(StoreLocation.storeURL(for: .production, in: base).path() == "/base/Stores/production/Leafi.store")
    }

    @Test func openingCreatesAProtectedFolderExcludedFromBackup() throws {
        let base = tempBase()
        defer { try? FileManager.default.removeItem(at: base) }
        let protector = RecordingProtector()
        let container = try StoreLocation.openContainer(for: .sandbox, in: base, protector: protector)
        container.mainContext.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try container.mainContext.save()

        let folder = StoreLocation.storeURL(for: .sandbox, in: base).deletingLastPathComponent()
        let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
        // The Simulator doesn't enforce file protection, so check what was requested.
        let protected = Set(protector.urls.map(\.lastPathComponent))
        #expect(protected.contains("sandbox"))
        #expect(protected.contains("Leafi.store"))
    }

    /// The real store lives under "Application Support", which has a space in its name. Paths must
    /// be the real ones, not web-encoded ("Application%20Support"): on a phone the encoded path doesn't
    /// exist, so protecting it failed and the store never opened.
    @Test func worksInAFolderWithASpaceInItsName() throws {
        let base = FileManager.default.temporaryDirectory.appending(path: "Leafi Test \(UUID().uuidString)/Application Support", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: base.deletingLastPathComponent()) }
        let protector = ExistingPathProtector()
        let container = try StoreLocation.openContainer(for: .production, in: base, protector: protector)
        container.mainContext.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try container.mainContext.save()
        let protected = Set(protector.paths.map { URL(filePath: $0).lastPathComponent })
        #expect(protected.contains("production"))
        #expect(protected.contains("Leafi.store"))     // each SQLite file found and protected too
        #expect(protector.paths.allSatisfy { !$0.contains("%20") })
    }

    @Test func fileProtectionUsesTheRealPath() {
        let url = URL(filePath: "/var/mobile/Library/Application Support/Stores/production", directoryHint: .isDirectory)
        #expect(CompleteFileProtection.fileSystemPath(url) == "/var/mobile/Library/Application Support/Stores/production/")
    }

    @Test func deletesSideFilesInAFolderWithASpace() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Leafi Test \(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let store = folder.appending(path: "Leafi.store")
        for suffix in ["", "-shm", "-wal"] {
            FileManager.default.createFile(atPath: store.path(percentEncoded: false) + suffix, contents: Data("x".utf8))
        }
        LeafiStore.deleteFiles(at: store)
        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))
        #expect(left.isEmpty)
    }

    @Test func storesForDifferentModesDoNotMix() throws {
        let base = tempBase()
        defer { try? FileManager.default.removeItem(at: base) }
        let sandbox = try StoreLocation.openContainer(for: .sandbox, in: base)
        sandbox.mainContext.insert(PlaidItemRecord(itemID: "i", institutionID: "x", institutionName: "Bank"))
        try sandbox.mainContext.save()
        let production = try StoreLocation.openContainer(for: .production, in: base)
        #expect(try production.mainContext.fetch(FetchDescriptor<PlaidItemRecord>()).isEmpty)
    }
}

private final class RecordingProtector: FileProtecting, @unchecked Sendable {
    var urls: [URL] = []
    func protect(_ url: URL) throws { urls.append(url) }
}

/// Behaves like a phone: protecting a path that doesn't exist fails.
private final class ExistingPathProtector: FileProtecting, @unchecked Sendable {
    var paths: [String] = []
    func protect(_ url: URL) throws {
        let path = CompleteFileProtection.fileSystemPath(url)
        guard FileManager.default.fileExists(atPath: path) else { throw CocoaError(.fileNoSuchFile) }
        paths.append(path)
    }
}
