import Testing
@testable import Leafi

/// What the card shows while it's being renamed: the typed name, or the original name when the
/// field is empty (clearing it goes back to the bank's name).
struct CardNamingTests {
    @Test func showsTheTypedName() {
        #expect(CardNaming.preview(typed: "  Daily  ", original: "Everyday Debit") == "Daily")
    }

    @Test func anEmptyNameShowsTheOriginal() {
        #expect(CardNaming.preview(typed: "", original: "Everyday Debit") == "Everyday Debit")
        #expect(CardNaming.preview(typed: "   ", original: "Everyday Debit") == "Everyday Debit")
    }

    @Test func namesAreKeptToAReadableLength() {
        #expect(CardNaming.limit == 40)
        #expect(CardNaming.preview(typed: String(repeating: "a", count: 60), original: "X").count == 40)
    }
}
