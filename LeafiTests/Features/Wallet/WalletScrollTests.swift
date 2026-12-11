import Foundation
import Testing
@testable import Leafi

/// The filter rows' positions change on every scroll frame; only whether they're pinned matters to
/// the screen, so that's all that's kept in view of SwiftUI (scrolling must not rebuild the Wallet).
@MainActor
struct WalletScrollTests {
    @Test func pinsOnceTheFiltersReachThePinnedRow() {
        let scroll = WalletScroll()
        scroll.pinnedPillsTop = 62
        scroll.pillsTop = 300
        #expect(!scroll.pinned)
        scroll.pillsTop = 62
        #expect(scroll.pinned)
        scroll.pillsTop = -400
        #expect(scroll.pinned)
        scroll.pillsTop = 120
        #expect(!scroll.pinned)
    }

    @Test func pullToRefreshStretchesCardsWithRubberBandDamping() {
        let scroll = WalletScroll()
        scroll.recordOffset(0, at: 1.0)
        #expect(scroll.cardSpringOffset(at: 1) == 0)

        scroll.recordOffset(-40, at: 1.05)
        for _ in 0..<25 { scroll.stepSpring(dt: 1.0 / 60.0) }
        let mid = scroll.cardSpringOffset(at: 1)
        #expect(mid > 5 && mid < CardStackSpring.maxGapStretch)
        #expect(scroll.cardSpringOffset(at: 2) > mid)

        scroll.recordOffset(-120, at: 1.10)
        for _ in 0..<25 { scroll.stepSpring(dt: 1.0 / 60.0) }
        #expect(scroll.cardSpringOffset(at: 1) > mid)
        #expect(scroll.cardSpringOffset(at: 1) < CardStackSpring.maxGapStretch)

        // Releasing back to rest smoothly settles back to zero.
        scroll.recordOffset(0, at: 1.30)
        for _ in 0..<120 { scroll.stepSpring(dt: 1.0 / 60.0) }
        #expect(scroll.cardSpringOffset(at: 1) == 0)
        #expect(scroll.cardSpringOffset(at: 2) == 0)
    }

    @Test func fastScrollBackToTopTriggersContinuousSpringReboundAndSettles() {
        let scroll = WalletScroll()
        scroll.recordOffset(500, at: 1.00)
        #expect(scroll.cardSpringOffset(at: 1) == 0)
        scroll.recordOffset(200, at: 1.08)
        scroll.recordOffset(0, at: 1.14)

        // Immediately at arrival, displacement starts from 0 (no jump) and rises smoothly from momentum.
        #expect(scroll.cardSpringOffset(at: 1) == 0)
        var peak: CGFloat = 0
        var minVal: CGFloat = 0
        for _ in 0..<120 {
            scroll.stepSpring(dt: 1.0 / 60.0)
            let y = scroll.cardSpringOffset(at: 1)
            peak = max(peak, y)
            minVal = min(minVal, y)
        }
        #expect(peak > 6)
        #expect(minVal < 0) // subtle physical compression rebound
        #expect(scroll.cardSpringOffset(at: 1) == 0)
    }

    @Test func slowScrollBackToTopDoesNotTriggerImpactBounce() {
        let scroll = WalletScroll()
        scroll.recordOffset(100, at: 1.0)
        scroll.recordOffset(50, at: 1.5)
        scroll.recordOffset(0, at: 2.0)
        for _ in 0..<20 { scroll.stepSpring(dt: 1.0 / 60.0) }
        #expect(scroll.cardSpringOffset(at: 1) == 0)
    }

    @Test func deliberatePullFromRestTriggersRefreshOncePerPull() {
        let scroll = WalletScroll()
        var refreshCount = 0
        scroll.onPullRefresh = { refreshCount += 1 }

        scroll.recordOffset(0, at: 1.00)
        scroll.recordOffset(-50, at: 1.08)
        #expect(scroll.pullRefreshProgress > 0 && scroll.pullRefreshProgress < 1)
        #expect(refreshCount == 0)

        scroll.recordOffset(-100, at: 1.15)
        #expect(refreshCount == 1)

        // Holding deeper doesn't re-fire.
        scroll.recordOffset(-120, at: 1.20)
        #expect(refreshCount == 1)

        // After returning to rest, a fresh pull can trigger again.
        scroll.recordOffset(0, at: 1.50)
        scroll.recordOffset(-100, at: 1.70)
        #expect(refreshCount == 2)
    }

    @Test func fastFlingBackToTopDoesNotAccidentallyTriggerRefresh() {
        let scroll = WalletScroll()
        var refreshCount = 0
        scroll.onPullRefresh = { refreshCount += 1 }

        scroll.recordOffset(500, at: 1.00)
        scroll.recordOffset(200, at: 1.08)
        scroll.recordOffset(0, at: 1.14)
        // Native UIScrollView overscroll bounce crosses refresh threshold.
        scroll.recordOffset(-110, at: 1.20)
        scroll.recordOffset(-60, at: 1.28)
        scroll.recordOffset(0, at: 1.45)

        #expect(refreshCount == 0)
        #expect(scroll.pullRefreshProgress == 0)
    }
}
