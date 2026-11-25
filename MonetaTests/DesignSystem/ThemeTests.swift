import Foundation
import Testing
@testable import Moneta

struct HexColorTests {
    @Test func parsesHexWithOrWithoutHash() {
        #expect(HexColor("#2557E6") == HexColor(red: 0x25, green: 0x57, blue: 0xE6))
        #expect(HexColor("ff4d5e") == HexColor(red: 0xFF, green: 0x4D, blue: 0x5E))
        #expect(HexColor("#12345") == nil)
        #expect(HexColor("#GGGGGG") == nil)
    }

    @Test func lightColorsGetDarkText() {
        #expect(HexColor("#FFFFFF")!.isLight)
        #expect(HexColor("#F3D27A")!.isLight)
        #expect(!HexColor("#1D1D20")!.isLight)
        #expect(!HexColor("#2557E6")!.isLight)
        #expect(!HexColor("#FF4D5E")!.isLight)
    }
}

struct MoneyFormatTests {
    @Test func formatsTotals() {
        #expect(MoneyFormat.amount(dec("2739")) == "$2,739.00")
        #expect(MoneyFormat.amount(dec("1284.1")) == "$1,284.10")
        #expect(MoneyFormat.amount(dec("445.4"), cents: false) == "$445")
        #expect(MoneyFormat.amount(dec("445.6"), cents: false) == "$446")
        #expect(MoneyFormat.amount(dec("-18"), cents: false) == "−$18")
    }

    @Test func formatsTransactionsWithDirection() {
        #expect(MoneyFormat.transaction(dec("64.21")) == "$64.21")  // expenses carry no sign
        #expect(MoneyFormat.transaction(dec("-2940")) == "+$2,940.00")
    }

    @Test func formatsSignedChanges() {
        #expect(MoneyFormat.signed(dec("38"), cents: false) == "+$38")
        #expect(MoneyFormat.signed(dec("-12"), cents: false) == "−$12")
        #expect(MoneyFormat.signed(0, cents: false) == "$0")
    }

    @Test func splitsDollarsAndCentsForBigNumbers() {
        #expect(MoneyFormat.parts(dec("445")) == ("$445", ".00"))
        #expect(MoneyFormat.parts(dec("1284.1")) == ("$1,284", ".10"))
        #expect(MoneyFormat.parts(dec("-64")) == ("−$64", ".00"))
    }
}
