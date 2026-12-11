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
    var didChange: Bool = false
}

/// Brings Plaid data into the store. Network calls run concurrently off the main thread; all pages
/// for a bank are fetched first and applied in batched queries with a single save, so a failed or
/// cancelled sync leaves the store unchanged (S-2, S-3, S-7, E-14).
@MainActor
final class SyncEngine {
    let context: ModelContext
    let plaid: PlaidDataSource
    let secrets: SecretStore

    init(context: ModelContext, plaid: PlaidDataSource, secrets: SecretStore) {
        self.context = context
        self.plaid = plaid
        self.secrets = secrets
    }

    private enum BankFetchOutcome: Sendable {
        case skipped
        case pages([TransactionsSyncPage])
        case needsLogin
        case cancelled
        case failed(String)
    }

    func syncTransactions() async -> SyncReport {
        var report = SyncReport()
        let items = (try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? []
        guard !items.isEmpty else { return report }

        let itemsByID = Dictionary(uniqueKeysWithValues: items.map { ($0.itemID, $0) })
        let work = items.map { (itemID: $0.itemID, cursor: $0.cursor) }
        let plaid = self.plaid
        let secrets = self.secrets

        // Fetch all banks' tokens and Plaid pages concurrently off the main actor.
        let outcomes: [(String, BankFetchOutcome)] = await withTaskGroup(of: (String, BankFetchOutcome).self) { group in
            for entry in work {
                group.addTask {
                    do {
                        guard let token = try await secrets.read(.accessToken(itemID: entry.itemID)) else {
                            return (entry.itemID, .skipped)
                        }
                        let pages = try await Self.fetchPages(plaid: plaid, token: token, from: entry.cursor)
                        try Task.checkCancellation()
                        return (entry.itemID, .pages(pages))
                    } catch let error as PlaidError where error.needsLogin {
                        return (entry.itemID, .needsLogin)
                    } catch is CancellationError {
                        return (entry.itemID, .cancelled)
                    } catch {
                        return (entry.itemID, .failed(error.localizedDescription))
                    }
                }
            }
            var collected: [(String, BankFetchOutcome)] = []
            collected.reserveCapacity(work.count)
            for await result in group { collected.append(result) }
            return collected
        }

        let store = TransactionWriter(context: context)
        var needsSave = false
        for (itemID, outcome) in outcomes {
            guard let item = itemsByID[itemID] else { continue }
            switch outcome {
            case .skipped, .cancelled:
                break
            case .needsLogin:
                if !item.needsAttention {
                    item.needsAttention = true
                    needsSave = true
                    report.didChange = true
                }
            case .failed(let message):
                report.failures.append(.init(itemID: itemID, message: message))
            case .pages(let pages):
                do {
                    let mutated = try store.apply(pages, itemID: item.itemID)
                    let newCursor = pages.last?.nextCursor ?? item.cursor
                    if newCursor != item.cursor { item.cursor = newCursor; needsSave = true }
                    if item.needsAttention { item.needsAttention = false; needsSave = true; report.didChange = true }
                    if mutated { needsSave = true; report.didChange = true }
                } catch {
                    report.failures.append(.init(itemID: itemID, message: error.localizedDescription))
                }
            }
        }
        if needsSave { try? context.save() }
        return report
    }

    /// S-5: ask Plaid to check every bank now, concurrently.
    func refreshFromBanks() async {
        let itemIDs = ((try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? []).map(\.itemID)
        guard !itemIDs.isEmpty else { return }
        let plaid = self.plaid
        let secrets = self.secrets
        await withDiscardingTaskGroup { group in
            for itemID in itemIDs {
                group.addTask {
                    guard let token = try? await secrets.read(.accessToken(itemID: itemID)) else { return }
                    try? await plaid.refreshTransactions(accessToken: token)
                }
            }
        }
    }

    private nonisolated static func fetchPages(plaid: PlaidDataSource, token: String, from cursor: String?) async throws -> [TransactionsSyncPage] {
        var pages: [TransactionsSyncPage] = []
        var cursor = cursor
        repeat {
            let page = try await plaid.syncTransactions(accessToken: token, cursor: cursor)
            pages.append(page)
            cursor = page.nextCursor
        } while pages.last?.hasMore == true
        return pages
    }
}
