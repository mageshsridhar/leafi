import Foundation
import Testing
@testable import Moneta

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
}
