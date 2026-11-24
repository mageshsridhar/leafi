import Foundation
import Testing
@testable import Moneta

struct BudgetCalculatorTests {
    private let jun = MonthKey(year: 2026, month: 6), nov = MonthKey(year: 2026, month: 11)
    private let today = LocalDate(year: 2026, month: 11, day: 23)

    private var groceries: BudgetPlan {
        BudgetPlan(category: .foodAndDrink, startMonth: jun, amounts: [jun: 500], modes: [jun: .rollOverAll])
    }
    private let spent: [MonthKey: Decimal] = [
        MonthKey(year: 2026, month: 6): 520, MonthKey(year: 2026, month: 7): 470, MonthKey(year: 2026, month: 8): 455,
        MonthKey(year: 2026, month: 9): 505, MonthKey(year: 2026, month: 10): 512, MonthKey(year: 2026, month: 11): 412,
    ]

    @Test func currentMonthStatusMatchesMockup() {
        let s = BudgetCalculator.status(for: groceries, in: nov, spentByMonth: spent, today: today)!
        #expect(s.budget == 500)
        #expect(s.carriedIn == 38)
        #expect(s.available == 538)
        #expect(s.spent == 412)
        #expect(s.left == 126)
        #expect(s.health == .onTrack)
    }

    @Test func paceUsesTodayInTheCurrentMonth() {
        let s = BudgetCalculator.status(for: groceries, in: nov, spentByMonth: spent, today: today)!
        #expect(s.pace == dec("538") * 23 / 30)
    }

    @Test func pastMonthsUseFullMonthPace() {
        let s = BudgetCalculator.status(for: groceries, in: MonthKey(year: 2026, month: 6), spentByMonth: spent, today: today)!
        #expect(s.pace == s.available)
        #expect(s.health == .over)
    }

    @Test func noStatusBeforeTheBudgetStarts() {
        #expect(BudgetCalculator.status(for: groceries, in: MonthKey(year: 2026, month: 5), spentByMonth: spent, today: today) == nil)
    }

    @Test func amountAndModeChangesApplyFromTheirMonth() {
        var plan = groceries
        plan.amounts[MonthKey(year: 2026, month: 11)] = 300
        plan.modes[MonthKey(year: 2026, month: 11)] = .dontRoll
        let s = BudgetCalculator.status(for: plan, in: nov, spentByMonth: spent, today: today)!
        #expect(s.budget == 300)
        #expect(s.carriedIn == 0)
        #expect(plan.amount(in: MonthKey(year: 2026, month: 10)) == 500)
    }

    @Test func historyReturnsOldestFirst() {
        let h = BudgetCalculator.history(for: groceries, endingIn: nov, months: 6, spentByMonth: spent, today: today)
        #expect(h.map(\.available) == [500, 480, 510, 555, 550, 538])
        #expect(h.map(\.month.month) == [6, 7, 8, 9, 10, 11])
    }

    @Test func historySkipsMonthsBeforeStart() {
        #expect(BudgetCalculator.history(for: groceries, endingIn: MonthKey(year: 2026, month: 7), months: 6, spentByMonth: spent, today: today).count == 2)
    }

    @Test func overallAddsBudgetsAndUsesTotalsForHealth() {
        let dining = BudgetPlan(category: .entertainment, startMonth: nov, amounts: [nov: 250], modes: [nov: .rollOverAll])
        let statuses = [BudgetCalculator.status(for: groceries, in: nov, spentByMonth: spent, today: today)!,
                        BudgetCalculator.status(for: dining, in: nov, spentByMonth: [nov: 268], today: today)!]
        let o = BudgetCalculator.overall(statuses)
        #expect(o.available == 788)
        #expect(o.spent == 680)
        #expect(o.left == 108)
        #expect(o.carriedIn == 38)
        #expect(o.health == .spendingFast)
    }
}
