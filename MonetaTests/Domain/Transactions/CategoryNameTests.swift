import Testing
@testable import Moneta

/// BR-8: Plaid's primary categories with readable names.
struct CategoryNameTests {
    @Test func knownCategoriesHaveShortNames() {
        #expect(CategoryID.foodAndDrink.displayName == "Food & Drink")
        #expect(CategoryID.rentAndUtilities.displayName == "Rent & Utilities")
        #expect(CategoryID.generalMerchandise.displayName == "Shopping")
        #expect(CategoryID.transportation.displayName == "Transport")
    }

    @Test func unknownCategoriesAreTitleCased() {
        #expect(CategoryID(rawValue: "PET_SUPPLIES").displayName == "Pet Supplies")
    }

    @Test func everyKnownCategoryHasAName() {
        for category in CategoryID.allKnown {
            #expect(!category.displayName.isEmpty)
            #expect(category.displayName != category.rawValue)
        }
    }

    @Test func pickerListsOnlySpendingCategories() {
        #expect(!CategoryID.budgetable.contains(.income))
        #expect(!CategoryID.budgetable.contains(.transferOut))
        #expect(CategoryID.budgetable.contains(.foodAndDrink))
    }
}
