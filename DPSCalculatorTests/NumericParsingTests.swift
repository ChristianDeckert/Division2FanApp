import Foundation
import Testing
@testable import DPSCalculator

@Suite("Number entry")
struct NumericParsingTests {
    let german = Locale(identifier: "de_DE")
    let english = Locale(identifier: "en_US")

    @Test(arguments: [
        ("12,5", 12.5), ("12.5", 12.5), ("150.000", 150_000), ("1.234,5", 1234.5),
        ("2,17", 2.17), ("650", 650), (",5", 0.5), ("5,", 5), (" 1 234 ", 1234),
    ])
    func german(_ text: String, expected: Double) {
        #expect(NumericParsing.parse(text, locale: german) == expected)
    }

    @Test(arguments: [
        ("12.5", 12.5), ("12,5", 12.5), ("150,000", 150_000), ("1,234.5", 1234.5), ("2.17", 2.17),
    ])
    func english(_ text: String, expected: Double) {
        #expect(NumericParsing.parse(text, locale: english) == expected)
    }

    @Test(arguments: ["", "abc", "1,2,3", "1.2.3,4,5", "-5", "12a"])
    func rejectsInvalidText(_ text: String) {
        #expect(NumericParsing.parse(text, locale: german) == nil)
        #expect(NumericParsing.parse(text, locale: english) == nil)
    }

    @Test func editingTextUsesTheLocaleDecimalSeparatorWithoutGrouping() {
        #expect(NumericParsing.editingText(for: 2.17, locale: german) == "2,17")
        #expect(NumericParsing.editingText(for: 150_000, locale: german) == "150000")
        #expect(NumericParsing.editingText(for: 2.17, locale: english) == "2.17")
    }
}
