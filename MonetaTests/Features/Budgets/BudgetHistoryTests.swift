import Foundation
import Testing
@testable import Moneta

struct BudgetHistoryTests {
    func s(_ month: Int, available: Decimal, spent: Decimal) -> BudgetStatus {
        BudgetStatus(category: .foodAndDrink, month: MonthKey(year: 2026, month: month), budget: 500, carriedIn: available - 500, available: available, spent: spent, pace: available)
    }

    @Test func barsAreScaledToTheLargestValue() {
        let bars = HistoryBar.bars(from: [s(10, available: 500, spent: 520), s(11, available: 480, spent: 240)])
        #expect(bars.map(\.label) == ["Oct", "Nov"])
        #expect(abs(bars[0].spentHeight - 1) < 0.0001)
        #expect(abs(bars[0].availableHeight - 500.0 / 520) < 0.0001)
        #expect(abs(bars[1].spentHeight - 240.0 / 520) < 0.0001)
        #expect(bars[0].isOver && !bars[1].isOver)
    }

    @Test func emptyHistoryHasNoBars() {
        #expect(HistoryBar.bars(from: []).isEmpty)
    }

    @Test func amountLineExplainsTheRollover() {
        #expect(BudgetDetailText.amountLine(s(11, available: 538, spent: 412)) == "$412 of $538 · $500 budget + $38 rolled in")
        #expect(BudgetDetailText.amountLine(s(11, available: 488, spent: 12)) == "$12 of $488 · $500 budget − $12 rolled in")
        #expect(BudgetDetailText.amountLine(s(11, available: 500, spent: 12)) == "$12 of $500")
    }
}
