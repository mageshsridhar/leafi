import Foundation
import Testing
@testable import Moneta

struct NeedsAttentionTests {
    func card(_ id: String, item: String, attention: Bool) -> Card {
        Card(id: id, itemID: item, name: id, bankName: "Bank", mask: "1", colorHex: "#2557E6", countsTowardBudgets: true, needsAttention: attention, sortOrder: 0)
    }

    @Test func countsBanksNotCards() {
        let cards = [card("a", item: "i1", attention: true), card("b", item: "i1", attention: true), card("c", item: "i2", attention: false)]
        let notice = NeedsAttention(cards: cards)
        #expect(notice?.bankCount == 1)
        #expect(notice?.firstCard.id == "a")
        #expect(notice?.message == "1 bank needs you to log in again")
    }

    @Test func pluralForSeveralBanks() {
        let cards = [card("a", item: "i1", attention: true), card("b", item: "i2", attention: true)]
        #expect(NeedsAttention(cards: cards)?.message == "2 banks need you to log in again")
    }

    @Test func nothingWhenAllBanksAreFine() {
        #expect(NeedsAttention(cards: [card("a", item: "i1", attention: false)]) == nil)
    }
}
