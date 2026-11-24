import Foundation
import Testing
@testable import Moneta

struct NextBillTests {
    let today = LocalDate(year: 2026, month: 11, day: 23)   // Monday

    func s(_ name: String, _ next: String, _ amount: String, hidden: Bool = false) -> RecurringStream {
        RecurringStream(id: name, accountID: "a", merchantName: name, category: .entertainment, detailedCategory: nil, frequency: .monthly,
                        direction: .outflow, status: .mature, lastAmount: dec(amount), previousAmount: nil,
                        predictedNextDate: LocalDate(next), kindOverride: nil, isHidden: hidden, isTracked: false)
    }

    @Test func showsTheSoonestActiveBill() {
        let text = NextBill.text(from: [s("Rent", "2026-12-01", "1850"), s("Spotify", "2026-11-26", "11.99"), s("Hidden", "2026-11-24", "5", hidden: true)], today: today)
        #expect(text == "Next bill: Spotify · Thu · $11.99")
    }

    @Test func saysTodayWhenDueToday() {
        #expect(NextBill.text(from: [s("Gym", "2026-11-23", "45")], today: today) == "Next bill: Gym · Today · $45.00")
    }

    @Test func nothingWhenNoBillsAreDue() {
        #expect(NextBill.text(from: [], today: today) == nil)
    }
}
