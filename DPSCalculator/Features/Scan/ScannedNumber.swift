import DamageEngine
import Foundation

/// A number in recognized text, with the unit written right after it.
nonisolated struct ScannedNumber: Hashable, Sendable {
    nonisolated enum Unit: Hashable, Sendable {
        case percent
        case seconds
        case milliseconds
        case rpm
        /// Metres or anything else no scanned field is measured in.
        case other
    }

    /// Digits and separators as read, e.g. "97,950" or "30,0".
    let digits: String
    let isNegative: Bool
    let unit: Unit?

    init(_ digits: String, isNegative: Bool = false, unit: Unit? = nil) {
        self.digits = digits
        self.isNegative = isNegative
        self.unit = unit
    }

    private static let english = Locale(identifier: "en_US")
    private static let german = Locale(identifier: "de_DE")

    /// What this number can mean as `field`. Empty when it can't be that field's value (a
    /// percentage for the rate of fire is a bonus, not the rate); more than one when the
    /// grouping and decimal conventions both give a plausible value.
    func values(for field: InputField, labelSaysMilliseconds: Bool = false) -> [Double] {
        guard !isNegative, Self.units(for: field).contains(unit) else { return [] }
        let readings = field.isWholeNumber ? wholeNumberReadings : decimalReadings
        var values: [Double] = []
        for reading in readings {
            let value = field == .reloadSeconds ? seconds(from: reading, labelSaysMilliseconds: labelSaysMilliseconds) : reading
            if field.isPlausibleScanValue(value), !values.contains(value) {
                values.append(value)
            }
        }
        return values
    }

    private static func units(for field: InputField) -> [Unit?] {
        switch field {
        case .weaponDamage, .magazineSize: [nil]
        case .rpm: [nil, .rpm]
        case .reloadSeconds: [nil, .seconds, .milliseconds]
        default: [nil, .percent]
        }
    }

    private var decimalReadings: [Double] {
        var readings: [Double] = []
        for locale in [Self.english, Self.german] {
            if let value = NumericParsing.parse(digits, locale: locale), !readings.contains(value) {
                readings.append(value)
            }
        }
        return readings
    }

    /// The game shows whole numbers without decimals, so a separator before three digits groups
    /// thousands: "1.000" is 1000, not 1.
    private var wholeNumberReadings: [Double] {
        let groups = digits.split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        if groups.count > 1, (1...3).contains(groups[0].count), groups.dropFirst().allSatisfy({ $0.count == 3 }),
           let value = Double(groups.joined()) {
            return [value]
        }
        return decimalReadings.filter { $0 == $0.rounded() }
    }

    /// Reload is shown in seconds or milliseconds; without a unit, more than 100 can only be milliseconds.
    private func seconds(from reading: Double, labelSaysMilliseconds: Bool) -> Double {
        switch unit {
        case .milliseconds: reading / 1000
        case .seconds: reading
        default: labelSaysMilliseconds || reading >= 100 ? reading / 1000 : reading
        }
    }
}

extension InputField {
    nonisolated var isWholeNumber: Bool {
        switch self {
        case .weaponDamage, .rpm, .magazineSize: true
        default: false
        }
    }

    /// Whether a Weapon Stats page can show `value`; anything else is a misread or a different number.
    nonisolated func isPlausibleScanValue(_ value: Double) -> Bool {
        switch self {
        case .weaponDamage: (100...100_000_000).contains(value)
        case .rpm: (10...2000).contains(value)
        case .magazineSize: (1...2000).contains(value)
        // Some guns reload instantly; anything else between 0 and 0.1 s is "2,170 ms" read as 2.17.
        case .reloadSeconds: value == 0 || (0.1...30).contains(value)
        case .critChance: (0...100).contains(value)
        case .critDamage, .headshotDamage: (0...1000).contains(value)
        default: (0...500).contains(value)
        }
    }
}

/// A recognized line cut into label text and numbers, in reading order.
nonisolated enum LineSegment: Hashable, Sendable {
    case label(String)
    case number(ScannedNumber)

    static func segments(of text: String) -> [LineSegment] {
        let characters = repairingDigits(Array(text))
        var segments: [LineSegment] = []
        var label = ""
        var index = 0

        func endLabel() {
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            if trimmed.filter(\.isLetter).count >= 2 {
                segments.append(.label(trimmed))
            }
            label = ""
        }

        while index < characters.count {
            if let (number, end) = number(at: index, in: characters) {
                endLabel()
                segments.append(.number(number))
                index = end
            } else {
                label.append(characters[index])
                index += 1
            }
        }
        endLabel()
        return segments
    }

    private static let lookalikes: [Character: Character] = ["O": "0", "o": "0", "I": "1", "l": "1", "|": "1"]
    private static let letterLookalikes: [Character: Character] = ["0": "o", "1": "i"]

    /// OCR reads "30.0" as "3O.0" and "Headshot" as "Headsh0t" now and then. A 0 or 1 between
    /// two letters becomes a letter. A lookalike next to a digit, or right after a digit's
    /// decimal separator, becomes that digit unless it sits inside a word.
    private static func repairingDigits(_ characters: [Character]) -> [Character] {
        var result = characters
        for index in characters.indices {
            let before = result[safe: index - 1]
            let after = characters[safe: index + 1]
            if let letter = letterLookalikes[characters[index]] {
                if before?.isLetter == true, after?.isLetter == true {
                    result[index] = letter
                }
                continue
            }
            guard let digit = lookalikes[characters[index]] else { continue }
            let isDecimalPlace = (before == "." || before == ",") && result[safe: index - 2]?.isASCIIDigit == true
            let nextToDigit = before?.isASCIIDigit == true || after?.isASCIIDigit == true || isDecimalPlace
            let insideWord = [before, after].contains { $0.map { $0.isLetter && lookalikes[$0] == nil } == true }
            if nextToDigit, !insideWord {
                result[index] = digit
            }
        }
        return result
    }

    private static func number(at start: Int, in characters: [Character]) -> (ScannedNumber, Int)? {
        var index = start
        var isNegative = false
        if ["+", "-", "−", "–"].contains(characters[index]) {
            guard index + 1 < characters.count, characters[index + 1].isASCIIDigit else { return nil }
            isNegative = characters[index] != "+"
            index += 1
        }
        guard characters[index].isASCIIDigit else { return nil }

        var digits = ""
        while index < characters.count {
            let character = characters[index]
            if character.isASCIIDigit {
                digits.append(character)
                index += 1
            } else if character == "." || character == ",", let skip = separatorLength(at: index, in: characters) {
                digits.append(character)
                index += skip
            } else if character == "\u{00A0}" || character == "\u{202F}", characters[safe: index + 1]?.isASCIIDigit == true {
                index += 1
            } else {
                break
            }
        }
        let (unit, end) = unit(at: index, in: characters)
        return (ScannedNumber(digits, isNegative: isNegative, unit: unit), end)
    }

    /// 1 for a separator followed by a digit, 2 for "97, 950" where OCR put a space into the
    /// grouping, `nil` when the separator ends the number.
    private static func separatorLength(at index: Int, in characters: [Character]) -> Int? {
        if characters[safe: index + 1]?.isASCIIDigit == true { return 1 }
        let isGroupAfterSpace = characters[safe: index + 1] == " "
            && (index + 2...index + 4).allSatisfy { characters[safe: $0]?.isASCIIDigit == true }
            && characters[safe: index + 5]?.isASCIIDigit != true
        return isGroupAfterSpace ? 2 : nil
    }

    private static func unit(at start: Int, in characters: [Character]) -> (ScannedNumber.Unit?, Int) {
        var index = start
        while characters[safe: index] == " " {
            index += 1
        }
        if characters[safe: index] == "%" {
            return (.percent, index + 1)
        }
        var word = ""
        while let character = characters[safe: index + word.count], character.isLetter {
            word.append(character)
        }
        let unit: ScannedNumber.Unit? = switch word.lowercased() {
        case "ms": .milliseconds
        case "s", "sec", "sek": .seconds
        case "rpm", "spm": .rpm
        case "m": .other
        default: nil
        }
        return unit == nil ? (nil, start) : (unit, index + word.count)
    }
}

private extension Character {
    nonisolated var isASCIIDigit: Bool { isASCII && isNumber }
}

private extension Array {
    nonisolated subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
