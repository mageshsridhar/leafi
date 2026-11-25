import CoreGraphics
import Foundation
import Testing
@testable import Moneta

struct WalletHeaderTests {
    @Test func summaryRightSideShowsLeftOrOver() {
        #expect(WalletHeader.budgetTitle(left: 695) == "Left in budgets")
        #expect(WalletHeader.budgetAmount(left: dec("695.4")) == "$695")
        #expect(WalletHeader.budgetTitle(left: -18) == "Over budgets")
        #expect(WalletHeader.budgetAmount(left: -18) == "$18")
    }

    @Test func ringShowsShareOfBudgetsSpent() {
        let totals = BudgetTotals(available: 1646, spent: 951, carriedIn: 0, pace: 1260)
        #expect(abs(WalletHeader.ringFraction(totals) - 951.0 / 1646) < 0.0001)
        #expect(WalletHeader.ringFraction(BudgetTotals(available: 100, spent: 140, carriedIn: 0, pace: 50)) == 1)
    }

    @Test func pinnedSummaryIsOneLine() {
        #expect(WalletHeader.pinnedSummary(spent: dec("2981.66"), left: 695) == "$2,981.66 spent · $695 left")
        #expect(WalletHeader.pinnedSummary(spent: 300, left: -18) == "$300.00 spent · $18 over")
    }

    @Test func pillsPinOnceTheyReachTheStickyBar() {
        #expect(!WalletHeader.isPinned(pillsTop: 600, pinnedPillsTop: 140))
        #expect(WalletHeader.isPinned(pillsTop: 140, pinnedPillsTop: 140))
    }
}

struct LockPolicyTests {
    @Test func debugBuildsSkipTheLockUnlessAsked() {
        #expect(!LockPolicy.isActive(requireFaceID: true, isDebug: true, arguments: []))
        #expect(LockPolicy.isActive(requireFaceID: true, isDebug: true, arguments: ["-RequireLock"]))
    }

    @Test func releaseBuildsFollowTheSetting() {
        #expect(LockPolicy.isActive(requireFaceID: true, isDebug: false, arguments: []))
        #expect(!LockPolicy.isActive(requireFaceID: false, isDebug: false, arguments: []))
    }
}
