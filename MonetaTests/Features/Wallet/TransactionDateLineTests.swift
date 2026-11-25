import Foundation
import Testing
@testable import Moneta

struct TransactionDateLineTests {
    var ny: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/New_York")!; return c }

    @Test func showsDateAndLocalTimeWhenTheBankGivesOne() {
        let time = ISO8601DateFormatter().date(from: "2026-11-22T23:42:00Z")!   // 6:42 PM in New York
        #expect(TransactionDateLine.text(date: LocalDate("2026-11-22")!, time: time, calendar: ny) == "Nov 22, 6:42 PM")
    }

    @Test func showsJustTheDateOtherwise() {
        #expect(TransactionDateLine.text(date: LocalDate("2026-11-22")!, time: nil, calendar: ny) == "Nov 22")
    }

    @Test func parsesPlaidTimestamps() {
        #expect(TransactionDateLine.parse("2026-11-22T23:42:00Z") != nil)
        #expect(TransactionDateLine.parse("2026-11-22T23:42:00.123Z") != nil)
        #expect(TransactionDateLine.parse(nil) == nil)
        #expect(TransactionDateLine.parse("nope") == nil)
    }
}
