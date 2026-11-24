import Testing
@testable import Moneta

struct AppInfoTests {
    @Test func displayNameIsMoneta() {
        #expect(AppInfo.displayName == "Moneta")
    }
}
