import CoreGraphics
import Testing
@testable import Moneta

struct WalletHeaderTests {
    @Test func budgetPillShowsOnlyTheAmount() {
        // The banner color already says on track / spending fast / over.
        #expect(WalletHeader.budgetPillText(left: 695.4) == "$695 left in budgets")
        #expect(WalletHeader.budgetPillText(left: -18) == "$18 over budgets")
    }

    @Test func pillsPinOnceTheyReachTheStickyBar() {
        #expect(!WalletHeader.isPinned(pillsTop: 600, pinnedPillsTop: 140))
        #expect(WalletHeader.isPinned(pillsTop: 140, pinnedPillsTop: 140))
        #expect(WalletHeader.isPinned(pillsTop: -50, pinnedPillsTop: 140))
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
