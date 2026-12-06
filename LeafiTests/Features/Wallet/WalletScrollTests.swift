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
}
