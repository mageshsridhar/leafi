import Foundation
import Testing
@testable import Leafi

struct AddAccountTests {
    @Test func meterFillsUsedSlots() {
        #expect(ConnectionMeter.segments(used: 3) == [true, true, true, false, false, false, false, false, false, false])
        #expect(ConnectionMeter.segments(used: 12).allSatisfy { $0 })
    }

    @Test func messagesForEachOutcome() {
        #expect(AddAccountText.message(for: .cancelled) == "No account was added.")
        #expect(AddAccountText.message(for: .linked(itemIDs: ["a"])) == nil)
        #expect(AddAccountText.message(for: LinkError.connectionLimitReached) == "You've used all 10 connections on Plaid's Trial plan.")
        #expect(AddAccountText.message(for: PlaidError(type: "INVALID_INPUT", code: "INVALID_API_KEYS", message: "bad")) == "Plaid didn't accept the API keys. Check them in Settings.")
        #expect(AddAccountText.message(for: URLError(.notConnectedToInternet)) == "Couldn't reach Plaid. Check your connection and try again.")
    }

    /// Any other Plaid error says what Plaid said (and its code), so a setup problem in the Plaid
    /// Dashboard can be found instead of hiding behind a generic message.
    @Test func otherPlaidErrorsShowPlaidsReason() {
        let error = PlaidError(type: "INVALID_REQUEST", code: "INVALID_FIELD", message: "hosted_link is not enabled for this client.")
        #expect(AddAccountText.message(for: error) == "Plaid couldn't start linking: hosted_link is not enabled for this client. (INVALID_FIELD)")
        // Anything else keeps the plain message, with a short code to tell failures apart.
        #expect(AddAccountText.message(for: CocoaError(.fileNoSuchFile)) == "Something went wrong. Nothing was changed. (NSCocoaErrorDomain 4)")
    }

    /// While the app can't reach its store, it won't link: a link made then would be lost and
    /// still use up one of Plaid's Trial connections.
    @Test func asksToUnlockWhenTheStoreIsUnavailable() {
        #expect(AddAccountText.message(for: LinkError.storeUnavailable) == "Unlock your phone, then try again. Nothing was changed.")
    }
}
