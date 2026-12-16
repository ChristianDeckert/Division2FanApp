import Foundation

/// Parses numbers the way players type them, in either convention: a German player may type
/// "12,5" or "12.5" and "150.000" for 150000; an English player "12.5" or "150,000".
nonisolated enum NumericParsing {
    static func parse(_ text: String, locale: Locale) -> Double? {
        let cleaned = text.filter { !$0.isWhitespace && $0 != "\u{00A0}" && $0 != "\u{202F}" }
        guard !cleaned.isEmpty else { return nil }

        let decimal = locale.decimalSeparator ?? "."
        let other = decimal == "," ? "." : ","

        if cleaned.contains(decimal) {
            let parts = cleaned.components(separatedBy: decimal)
            guard parts.count == 2 else { return nil }
            let integer = parts[0].replacingOccurrences(of: other, with: "")
            guard isGroupedInteger(parts[0], separator: other) || !parts[0].contains(other) else { return nil }
            return number(integer: integer, fraction: parts[1])
        }

        if cleaned.contains(other) {
            if isGroupedInteger(cleaned, separator: other) {
                return number(integer: cleaned.replacingOccurrences(of: other, with: ""), fraction: "")
            }
            let parts = cleaned.components(separatedBy: other)
            guard parts.count == 2 else { return nil }
            return number(integer: parts[0], fraction: parts[1])
        }

        return number(integer: cleaned, fraction: "")
    }

    /// "1.234.567" style: every group after a separator has exactly three digits.
    private static func isGroupedInteger(_ text: String, separator: String) -> Bool {
        let groups = text.components(separatedBy: separator)
        guard groups.count > 1, let first = groups.first, (1...3).contains(first.count) else { return false }
        return groups.allSatisfy { $0.allSatisfy(isASCIIDigit) }
            && groups.dropFirst().allSatisfy { $0.count == 3 }
    }

    private static func number(integer: String, fraction: String) -> Double? {
        let integer = integer.isEmpty ? "0" : integer
        guard integer.allSatisfy(isASCIIDigit), fraction.allSatisfy(isASCIIDigit) else { return nil }
        return Double(fraction.isEmpty ? integer : "\(integer).\(fraction)")
    }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    static func editingText(for value: Double, locale: Locale) -> String {
        value.formatted(.number.locale(locale).grouping(.never).precision(.fractionLength(0...2)))
    }
}
