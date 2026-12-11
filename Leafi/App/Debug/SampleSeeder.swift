#if DEBUG
import Foundation
import SwiftData

/// Fills a store with realistic example data for screenshots (`-SampleData`). Debug builds only.
@MainActor
enum SampleSeeder {
    static var isRequested: Bool { ProcessInfo.processInfo.arguments.contains("-SampleData") }
    /// `-NeedsAttention` also flags one bank as needing a new login, for screenshots.
    static var flagsAttention: Bool { ProcessInfo.processInfo.arguments.contains("-NeedsAttention") }
    /// `-SampleHistory` adds two years of everyday spending (about 1,250 more transactions), to
    /// check the app with as much data as a real account has.
    static var addsHistory: Bool { ProcessInfo.processInfo.arguments.contains("-SampleHistory") }

    static func seed(_ context: ModelContext, today: LocalDate) throws {
        guard try context.fetchCount(FetchDescriptor<PlaidItemRecord>()) == 0 else { return }
        for card in SampleData.cards {
            let item = PlaidItemRecord(itemID: card.itemID, institutionID: card.itemID, institutionName: card.bankName)
            item.primaryColorHex = card.colorHex
            item.needsAttention = flagsAttention && card.id == "travel"
            context.insert(item)
            context.insert(AccountRecord(accountID: card.id, itemID: card.itemID, name: card.name, mask: card.mask, type: "credit"))
            let settings = CardSettingsRecord(accountID: card.id)
            settings.sortOrder = card.sortOrder
            context.insert(settings)
        }
        let month = today.monthKey, last = month.previous
        var cal = Calendar.current
        cal.timeZone = .current
        let iso = ISO8601DateFormatter()
        var n = 0
        func add(_ merchant: String, _ amount: String, _ category: CategoryID, _ card: String, day: Int, in m: MonthKey, pending: Bool = false, note: String? = nil) {
            guard m < month || day <= today.day else { return }
            n += 1
            let t = TransactionRecord(transactionID: "sample-\(n)", accountID: card, amount: Decimal(string: amount)!,
                                      date: LocalDate(year: m.year, month: m.month, day: min(day, m.numberOfDays)).isoString,
                                      merchantName: merchant, categoryPrimary: category.rawValue)
            t.isPending = pending
            // A plausible local time of day so rows show "Nov 22, 6:42 PM" like real banks that send times.
            if let at = cal.date(from: DateComponents(year: m.year, month: m.month, day: min(day, m.numberOfDays), hour: 8 + (n * 5) % 13, minute: (n * 17) % 60)) {
                t.datetime = iso.string(from: at)
            }
            context.insert(t)
            if let note { context.insert(TransactionEditRecord(transactionID: t.transactionID, note: note)) }
        }
        // This month
        let plan: [(String, String, CategoryID, String, Int)] = [
            ("Whole Foods", "88.40", .foodAndDrink, "debit", 2), ("Blue Bottle", "6.50", .foodAndDrink, "debit", 3),
            ("Shell", "52.30", .transportation, "travel", 4), ("Target", "64.90", .generalMerchandise, "rewards", 5),
            ("Trader Joe's", "51.77", .foodAndDrink, "rewards", 7), ("AMC", "28.00", .entertainment, "rewards", 8),
            ("Chipotle", "18.40", .foodAndDrink, "rewards", 9), ("Con Edison", "96.00", .rentAndUtilities, "debit", 10),
            ("Uber", "18.20", .transportation, "travel", 11), ("Sephora", "42.00", .personalCare, "cashback", 12),
            ("Sweetgreen", "16.85", .foodAndDrink, "cashback", 13), ("Verizon", "85.00", .rentAndUtilities, "debit", 14),
            ("Amazon", "31.40", .generalMerchandise, "rewards", 15), ("Whole Foods", "92.15", .foodAndDrink, "debit", 16),
            ("Barber", "26.00", .personalCare, "cashback", 17), ("Pizza Place", "34.60", .foodAndDrink, "travel", 18),
            ("Uniqlo", "43.70", .generalMerchandise, "rewards", 19), ("Whole Foods", "77.40", .foodAndDrink, "debit", 20),
            ("Chipotle", "24.90", .foodAndDrink, "rewards", 22), ("Shell", "25.50", .transportation, "travel", 22),
            ("Trader Joe's", "64.21", .foodAndDrink, "rewards", 23), ("Starbucks", "12.00", .foodAndDrink, "cashback", 23),
            ("Spotify", "11.99", .entertainment, "rewards", 1), ("Netflix", "17.49", .entertainment, "rewards", 6),
            ("Rent", "1850.00", .rentAndUtilities, "debit", 1),
        ]
        for p in plan { add(p.0, p.1, p.2, p.3, day: p.4, in: month, pending: p.0 == "Starbucks" && p.4 == today.day) }
        if addsHistory {
            var m = last
            for _ in 0..<24 {
                for p in plan { add(p.0, p.1, p.2, p.3, day: p.4, in: m); add(p.0, p.1, p.2, p.3, day: min(28, p.4 + 3), in: m) }
                m = m.previous
            }
        }
        add("Payroll", "-2940.00", .income, "debit", day: 7, in: month)
        add("Payroll", "-2940.00", .income, "debit", day: 21, in: month)
        add("Card Payment", "1200.00", .loanPayments, "debit", day: 12, in: month)
        add("Target", "-18.00", .generalMerchandise, "rewards", day: 16, in: month, note: "Returned lamp")
        add("JetBlue", "120.00", .travel, "travel", day: 6, in: month, note: "Flight to Boston")
        // Last month, for rollover
        for (merchant, amount, category, day) in [("Whole Foods", "512.00", CategoryID.foodAndDrink, 10), ("Target", "240.00", .generalMerchandise, 12),
                                                  ("Shell", "192.00", .transportation, 14), ("AMC", "80.00", .entertainment, 9),
                                                  ("Con Edison", "200.00", .rentAndUtilities, 10), ("Sephora", "50.00", .personalCare, 11),
                                                  ("Netflix", "15.49", .entertainment, 6)] {
            add(merchant, amount, category, "debit", day: day, in: last)
        }
        // Budgets started last month
        for (category, amount, mode) in [(CategoryID.foodAndDrink, "550", RolloverMode.rollOverAll), (.generalMerchandise, "300", .rollOverAll),
                                         (.transportation, "180", .rollOverAll), (.entertainment, "80", .dontRoll),
                                         (.travel, "200", .onlySavings), (.personalCare, "50", .rollOverAll)] {
            let b = BudgetRecord(category: category.rawValue, startMonth: last.id)
            context.insert(b)
            b.changes.append(BudgetChangeRecord(month: last.id, amount: Decimal(string: amount)!, mode: mode.rawValue))
        }
        // Recurring
        func next(_ day: Int) -> String {
            let m = day >= today.day ? month : month.next
            return LocalDate(year: m.year, month: m.month, day: min(day, m.numberOfDays)).isoString
        }
        let streams: [(String, String, String?, CategoryID, String, String, Int, String)] = [
            ("spotify", "11.99", "11.99", .entertainment, "MONTHLY", "rewards", 26, "MATURE"),
            ("verizon", "85.00", "85.00", .rentAndUtilities, "MONTHLY", "debit", 28, "MATURE"),
            ("netflix", "17.49", "15.49", .entertainment, "MONTHLY", "rewards", 29, "MATURE"),
            ("rent", "1850.00", "1850.00", .rentAndUtilities, "MONTHLY", "debit", 1, "MATURE"),
            ("gym", "45.00", "45.00", .personalCare, "MONTHLY", "travel", 3, "MATURE"),
            ("cloud", "2.99", "2.99", .generalServices, "MONTHLY", "rewards", 5, "MATURE"),
            ("hulu", "7.99", nil, .entertainment, "MONTHLY", "cashback", 9, "EARLY_DETECTION"),
            ("payroll", "-2940.00", "-2940.00", .income, "SEMI_MONTHLY", "debit", 7, "MATURE"),
        ]
        for s in streams {
            let names = ["spotify": "Spotify", "verizon": "Verizon", "netflix": "Netflix", "rent": "Rent", "gym": "Gym", "cloud": "Cloud storage", "hulu": "Hulu", "payroll": "Payroll"]
            let r = RecurringStreamRecord(streamID: s.0, accountID: s.5, merchantName: names[s.0]!, categoryPrimary: s.3.rawValue,
                                          frequency: s.4, direction: s.1.hasPrefix("-") ? "inflow" : "outflow", status: s.7,
                                          lastAmount: Decimal(string: s.1)!)
            r.previousAmount = s.2.flatMap { Decimal(string: $0) }
            r.categoryDetailed = s.0 == "gym" ? "PERSONAL_CARE_GYMS_AND_FITNESS_CENTERS" : nil
            r.predictedNextDate = next(s.6)
            context.insert(r)
        }
        try context.save()
    }
}
#endif
