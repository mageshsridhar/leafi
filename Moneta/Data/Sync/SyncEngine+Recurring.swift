import Foundation
import SwiftData

extension SyncEngine {
    static let recurringMaxAge: TimeInterval = 12 * 3600

    /// S-4: refreshes recurring streams at most every 12 hours unless `force` is set
    /// (opening the Recurring page with old data forces it).
    func syncRecurring(now: Date = .now, force: Bool = false) async -> SyncReport {
        var report = SyncReport()
        for item in (try? context.fetch(FetchDescriptor<PlaidItemRecord>())) ?? [] {
            if !force, let fetched = item.recurringFetchedAt, now.timeIntervalSince(fetched) < Self.recurringMaxAge { continue }
            do {
                guard let token = try await secrets.read(.accessToken(itemID: item.itemID)) else { continue }
                let streams = try await plaid.recurringStreams(accessToken: token)
                try Task.checkCancellation()
                try apply(streams, to: item, now: now)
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

    private func apply(_ streams: [PlaidRecurringStream], to item: PlaidItemRecord, now: Date) throws {
        let itemID = item.itemID
        let accountIDs = Set(try context.fetch(FetchDescriptor<AccountRecord>(predicate: #Predicate { $0.itemID == itemID })).map(\.accountID))
        let returned = Set(streams.map(\.streamId))
        // Remove this bank's streams Plaid no longer returns. User edits stay (E-12).
        for old in try context.fetch(FetchDescriptor<RecurringStreamRecord>()) where accountIDs.contains(old.accountID) && !returned.contains(old.streamID) {
            context.delete(old)
        }
        for s in streams {
            let history = try transactions(s.transactionIds)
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
        try context.save()
    }

    /// The stream's stored transactions, newest first.
    private func transactions(_ ids: [String]) throws -> [TransactionRecord] {
        try context.fetch(FetchDescriptor<TransactionRecord>(predicate: #Predicate { ids.contains($0.transactionID) }))
            .sorted { $0.date > $1.date }
    }
}
