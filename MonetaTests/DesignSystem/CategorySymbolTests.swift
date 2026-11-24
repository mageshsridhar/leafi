import Testing
import UIKit
@testable import Moneta

struct CategorySymbolTests {
    @Test func everyKnownCategoryHasARealSymbol() {
        for category in CategoryID.allKnown {
            #expect(UIImage(systemName: category.symbol) != nil, "\(category.rawValue) → \(category.symbol) isn't an SF Symbol")
        }
    }

    @Test func symbolsAreDistinctAcrossBudgetableCategories() {
        let symbols = CategoryID.budgetable.map(\.symbol)
        #expect(Set(symbols).count == symbols.count)
    }

    @Test func unknownCategoriesGetAGenericSymbol() {
        #expect(CategoryID(rawValue: "PET_SUPPLIES").symbol == "tag")
    }
}
