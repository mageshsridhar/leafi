import Foundation
import Testing
@testable import Leafi

struct RecurringRulesTests {
    private func stream(_ amount: Decimal, _ frequency: RecurringFrequency = .monthly, previous: Decimal? = nil,
                        direction: RecurringDirection = .outflow, status: RecurringStatus = .mature,
                        category: CategoryID = .rentAndUtilities, detailed: String? = nil,
                        kindOverride: RecurringKind? = nil, hidden: Bool = false, tracked: Bool = false) -> RecurringStream {
        RecurringStream(id: UUID().uuidString, accountID: "card", merchantName: "M", category: category,
                        detailedCategory: detailed, frequency: frequency, direction: direction, status: status,
                        lastAmount: amount, previousAmount: previous, predictedNextDate: LocalDate("2026-11-26"),
                        kindOverride: kindOverride, isHidden: hidden, isTracked: tracked)
    }

    // MARK: Monthly equivalents (R-1, R-4)

    @Test func convertsFrequenciesToMonthly() {
        #expect(stream(12, .weekly).monthlyAmount == 52)
        #expect(stream(12, .biweekly).monthlyAmount == 26)
        #expect(stream(10, .semiMonthly).monthlyAmount == 20)
        #expect(stream(85, .monthly).monthlyAmount == 85)
        #expect(stream(84, .annually).monthlyAmount == 7)
        #expect(stream(9, .unknown).monthlyAmount == 9)
    }

    @Test func monthlyTotalCountsActiveOutflowsOnly() {
        let streams = [stream(1850), stream(85), stream(2940, direction: .inflow), stream(15, hidden: true),
                       stream(8, status: .earlyDetection), stream(5, status: .tombstoned)]
        #expect(Recurring.monthlyTotal(streams) == 1935)
    }

    @Test func trackedEarlyDetectionStreamsCount() {
        #expect(Recurring.monthlyTotal([stream(8, status: .earlyDetection, tracked: true)]) == 8)
    }

    // MARK: BR-9 price increase

    @Test func flagsIncreasesOfFiftyCentsOrMore() {
        #expect(stream(dec("17.49"), previous: dec("15.49")).priceIncrease == 2)
        #expect(stream(dec("10.50"), previous: 10).priceIncrease == dec("0.50"))
    }

    @Test func ignoresSmallChangesAndDecreases() {
        #expect(stream(dec("10.49"), previous: 10).priceIncrease == nil)
        #expect(stream(9, previous: 10).priceIncrease == nil)
        #expect(stream(9).priceIncrease == nil)
    }

    // MARK: BR-10 subscription vs bill

    @Test func entertainmentAndGymsAreSubscriptions() {
        #expect(stream(11, category: .entertainment).kind == .subscription)
        #expect(stream(45, category: .personalCare, detailed: "PERSONAL_CARE_GYMS_AND_FITNESS_CENTERS").kind == .subscription)
    }

    @Test func everythingElseIsABill() {
        #expect(stream(85, category: .rentAndUtilities).kind == .bill)
        #expect(stream(20, category: .personalCare).kind == .bill)
    }

    @Test func userChoiceWins() {
        #expect(stream(85, category: .rentAndUtilities, kindOverride: .subscription).kind == .subscription)
        #expect(stream(11, category: .entertainment, kindOverride: .bill).kind == .bill)
    }

    @Test func subscriptionTotalsPerMonthAndYear() {
        let streams = [stream(dec("17.49"), category: .entertainment), stream(84, .annually, category: .entertainment), stream(85)]
        #expect(Recurring.subscriptionTotals(streams) == (monthly: dec("24.49"), yearly: dec("293.88")))
    }

    // MARK: R-6 possible subscriptions

    @Test func possibleSubscriptionsAreUntrackedEarlyDetections() {
        let a = stream(8, status: .earlyDetection), b = stream(9, status: .earlyDetection, tracked: true), c = stream(9, status: .earlyDetection, hidden: true)
        #expect(Recurring.possible([a, b, c, stream(1)]).map(\.id) == [a.id])
    }

    @Test func canceledStreamsStopCountingAndReportMonthlySavings() {
        let active = stream(dec("11.99"), category: .entertainment)
        let canceledSub = stream(dec("17.49"), category: .entertainment, hidden: true)
        let canceledAnnual = stream(120, .annually, category: .entertainment, hidden: true)
        let canceledIncome = stream(2000, direction: .inflow, hidden: true)
        let all = [active, canceledSub, canceledAnnual, canceledIncome]
        #expect(Recurring.monthlyTotal(all) == dec("11.99"))
        #expect(Recurring.subscriptionTotals(all).monthly == dec("11.99"))
        #expect(Recurring.canceledMonthlySavings(all) == dec("27.49"))
    }
}
