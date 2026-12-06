import Testing
@testable import Leafi

struct AppInfoTests {
    @Test func displayNameIsLeafi() {
        #expect(AppInfo.displayName == "Leafi")
    }
}
