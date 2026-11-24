import Foundation
import SwiftData

/// The Plaid calls sync needs (E-9).
protocol PlaidDataSource: Sendable {
    func syncTransactions(accessToken: String, cursor: String?) async throws -> TransactionsSyncPage
    func recurringStreams(accessToken: String) async throws -> [PlaidRecurringStream]
    func refreshTransactions(accessToken: String) async throws
}

extension PlaidClient: PlaidDataSource {}

struct SyncReport: Sendable {
    struct Failure: Sendable { let itemID: String; let message: String }
    var failures: [Failure] = []
}

/// Brings Plaid data into the store. Network calls run off the main thread; all pages for a
/// bank are fetched first and then applied in one save, so a failed or cancelled sync leaves
/// the store unchanged (S-2, S-3, S-7, E-14).
@MainActor
final class SyncEngine {
    private let context: ModelContext
    private let plaid: PlaidDataSource
    private let secrets: SecretStore

    init(context: ModelContext, plaid: PlaidDataSource, secrets: SecretStore) {
        self.context = context
        self.plaid = plaid
        self.secrets = secrets
    }

    func syncTransactions() async -> SyncReport {
        var report = SyncReport()
        for item in (try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? [] {
            do {
                guard let token = try await secrets.read(.accessToken(itemID: item.itemID)) else { continue }
                let pages = try await fetchPages(token: token, from: item.cursor)
                try Task.checkCancellation()
                try apply(pages, to: item)
            } catch let error as PlaidError where error.needsLogin {
                item.needsAttention = true
                try? context.save()
            } catch is CancellationError {
                break
            } catch {
                report.failures.append(.init(itemID: item.itemID, message: error.localizedDescription))
            }
        }
        return report
    }

    /// S-5: ask Plaid to check every bank now.
    func refreshFromBanks() async {
        for item in (try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? [] {
            guard let token = try? await secrets.read(.accessToken(itemID: item.itemID)) else { continue }
            try? await plaid.refreshTransactions(accessToken: token)
        }
    }

    private func fetchPages(token: String, from cursor: String?) async throws -> [TransactionsSyncPage] {
        var pages: [TransactionsSyncPage] = []
        var cursor = cursor
        repeat {
            let page = try await plaid.syncTransactions(accessToken: token, cursor: cursor)
            pages.append(page)
            cursor = page.nextCursor
        } while pages.last?.hasMore == true
        return pages
    }

    private func apply(_ pages: [TransactionsSyncPage], to item: PlaidItemRecord) throws {
        let store = TransactionWriter(context: context)
        for page in pages {
            page.accounts.forEach { store.upsert($0, itemID: item.itemID) }
            try (page.added + page.modified).forEach { try store.upsert($0) }
            try page.removedIDs.forEach { try store.remove($0) }
        }
        item.cursor = pages.last?.nextCursor ?? item.cursor
        item.needsAttention = false
        try context.save()
    }
}
