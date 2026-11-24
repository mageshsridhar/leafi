import Foundation
import SwiftData
import Testing
@testable import Moneta

@MainActor
struct StoreLocationTests {
    private func tempBase() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "moneta-base-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    @Test func eachPlaidModeHasItsOwnStore() {
        let base = URL(filePath: "/base", directoryHint: .isDirectory)
        #expect(StoreLocation.storeURL(for: .sandbox, in: base).path() == "/base/Stores/sandbox/Moneta.store")
        #expect(StoreLocation.storeURL(for: .production, in: base).path() == "/base/Stores/production/Moneta.store")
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
        #expect(protected.contains("Moneta.store"))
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
