import Foundation
import SwiftData

extension SyncEngine {
    static let recurringMaxAge: TimeInterval = 12 * 3600

    private enum RecurringFetchOutcome: Sendable {
        case skipped
        case streams([PlaidRecurringStream])
        case needsLogin
        case cancelled
        case failed(String)
    }

    /// S-4: refreshes recurring streams at most every 12 hours unless `force` is set
    /// (opening the Recurring page with old data forces it).
    func syncRecurring(now: Date = .now, force: Bool = false) async -> SyncReport {
        var report = SyncReport()
        let items = (try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? []
        let staleItems = items.filter { item in
            if force { return true }
            guard let fetched = item.recurringFetchedAt else { return true }
            return now.timeIntervalSince(fetched) >= Self.recurringMaxAge
        }
        guard !staleItems.isEmpty else { return report }

        let itemsByID = Dictionary(uniqueKeysWithValues: staleItems.map { ($0.itemID, $0) })
        let staleIDs = staleItems.map(\.itemID)
        let plaid = self.plaid
        let secrets = self.secrets

        let outcomes: [(String, RecurringFetchOutcome)] = await withTaskGroup(of: (String, RecurringFetchOutcome).self) { group in
            for itemID in staleIDs {
                group.addTask {
                    do {
                        guard let token = try await secrets.read(.accessToken(itemID: itemID)) else {
                            return (itemID, .skipped)
                        }
                        let streams = try await plaid.recurringStreams(accessToken: token)
                        try Task.checkCancellation()
                        return (itemID, .streams(streams))
                    } catch let error as PlaidError where error.needsLogin {
                        return (itemID, .needsLogin)
                    } catch is CancellationError {
                        return (itemID, .cancelled)
                    } catch {
                        return (itemID, .failed(error.localizedDescription))
                    }
                }
            }
            var collected: [(String, RecurringFetchOutcome)] = []
            collected.reserveCapacity(staleIDs.count)
            for await result in group { collected.append(result) }
            return collected
        }

        // Pre-fetch every referenced transaction across all updated banks in ONE batched SQLite query.
        var allTxIDs: Set<String> = []
        for (_, outcome) in outcomes {
            if case .streams(let streams) = outcome {
                for s in streams { allTxIDs.formUnion(s.transactionIds) }
            }
        }
        var txByID: [String: TransactionRecord] = [:]
        if !allTxIDs.isEmpty {
            let idsArray = Array(allTxIDs)
            let fetched = (try? context.fetch(FetchDescriptor<TransactionRecord>(predicate: #Predicate { idsArray.contains($0.transactionID) }))) ?? []
            txByID.reserveCapacity(fetched.count)
            for t in fetched { txByID[t.transactionID] = t }
        }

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
            case .streams(let streams):
                do {
                    try apply(streams, to: item, now: now, transactionsByID: txByID)
                    needsSave = true
                    report.didChange = true
                } catch {
                    report.failures.append(.init(itemID: itemID, message: error.localizedDescription))
                }
            }
        }
        if needsSave { try? context.save() }
        return report
    }

    private func apply(_ streams: [PlaidRecurringStream], to item: PlaidItemRecord, now: Date,
                       transactionsByID: [String: TransactionRecord]) throws {
        let itemID = item.itemID
        let accountIDs = Array(Set(try context.fetch(FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.itemID == itemID })).map(\.accountID)))
        let returned = Set(streams.map(\.streamId))
        // Remove this bank's streams Plaid no longer returns. User edits stay (E-12).
        if !accountIDs.isEmpty {
            let existing = try context.fetch(FetchDescriptor<RecurringStreamRecord>(predicate: #Predicate { accountIDs.contains($0.accountID) }))
            for old in existing where !returned.contains(old.streamID) && !old.streamID.hasPrefix(RecurringStream.manualPrefix) {
                context.delete(old)
            }
        }
        for s in streams {
            let history = s.transactionIds.compactMap { transactionsByID[$0] }.sorted { $0.date > $1.date }
            let r = RecurringStreamRecord(streamID: s.streamId, accountID: s.accountId, merchantName: s.displayName,
                                          categoryPrimary: s.personalFinanceCategory?.primary ?? CategoryID.other.rawValue,
                                          frequency: s.frequency, direction: s.direction.rawValue, status: s.status,
                                          lastAmount: s.lastAmount.amount)
            r.categoryDetailed = s.personalFinanceCategory?.detailed
            r.predictedNextDate = s.predictedNextDate
            r.previousAmount = history.count >= 2 ? history[1].amount : nil
            r.logoURL = history.first?.logoURL
            context.insert(r)
        }
        item.recurringFetchedAt = now
    }
}
