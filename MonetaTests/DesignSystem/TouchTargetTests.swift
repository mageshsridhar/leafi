import Testing
@testable import Moneta

/// Apple's minimum touch target is 44×44 pt.
struct TouchTargetTests {
    @Test func sharedControlsMeetTheMinimum() {
        #expect(TouchTarget.minimum == 44)
        #expect(BannerButton.hitSize >= TouchTarget.minimum)
        #expect(FilterPill.minHitHeight >= TouchTarget.minimum)
    }

    @Test func visualSizesStayCompact() {
        #expect(BannerButton.visualSize == 32)
    }
}
