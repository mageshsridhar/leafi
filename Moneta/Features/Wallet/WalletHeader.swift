import CoreGraphics
import Foundation

enum WalletHeader {
    /// The banner's color shows health, so the pill only needs the amount.
    static func budgetPillText(left: Decimal) -> String {
        left < 0 ? "\(MoneyFormat.amount(-left, cents: false)) over budgets" : "\(MoneyFormat.amount(left, cents: false)) left in budgets"
    }

    /// The filter pills pin (with the title, total and buttons) once the scrolling pills reach
    /// the pinned bar's pill row.
    static func isPinned(pillsTop: CGFloat, pinnedPillsTop: CGFloat) -> Bool { pillsTop <= pinnedPillsTop }
}
