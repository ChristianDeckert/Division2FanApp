import DamageEngine
import Foundation

/// What a piece of label text on the Weapon Stats page names, in English or German, tolerating
/// OCR noise: casing, missing spaces, umlauts and a misread letter in longer words.
nonisolated enum StatLabel: Equatable, Sendable {
    /// One of the scanned fields. `isExact` is false when a word was only partly readable.
    case field(InputField, isExact: Bool)
    /// Fits several stats, e.g. two labels that ran together.
    case unclear([InputField])
    /// Anything else: a stat the scan leaves alone, a heading, a gun name.
    case other

    init(_ text: String) {
        let letters = Self.normalized(text)
        let specific = Self.patterns.compactMap { $0.match(in: letters) }
        let matches = specific.isEmpty ? Self.genericWeaponDamage.compactMap { $0.match(in: letters) } : specific
        guard let best = matches.max(by: { $0.score < $1.score }) else {
            self = .other
            return
        }
        // A weaker match only conflicts when it names a different stat with words the best match
        // doesn't cover ("Total weapon damage" covers "weapon damage").
        let conflicts = matches.filter { $0.pattern.field != best.pattern.field && !best.pattern.covers($0.pattern) }
        if conflicts.isEmpty {
            if let field = best.pattern.field {
                self = .field(field, isExact: best.edits == 0)
            } else {
                self = .other
            }
            return
        }
        var fields: [InputField] = []
        for field in ([best] + conflicts).compactMap(\.pattern.field) where !fields.contains(field) {
            fields.append(field)
        }
        self = fields.isEmpty ? .other : .unclear(fields)
    }

    /// Lowercase ASCII letters only: "Schaden an Rüstung" becomes "schadenanrustung".
    static func normalized(_ text: String) -> [UInt8] {
        let folded = text.replacingOccurrences(of: "ß", with: "ss")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased()
        return folded.utf8.filter { (UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) }
    }

    /// Whether the label says its value is in milliseconds, as in "Reload speed (ms)".
    static func mentionsMilliseconds(_ text: String) -> Bool {
        text.lowercased().split(whereSeparator: { !$0.isLetter }).contains("ms")
    }

    nonisolated private struct Pattern {
        let words: [[UInt8]]
        /// `nil` for a stat the scan leaves alone.
        let field: InputField?

        init(_ words: [String], _ field: InputField?) {
            self.words = words.map { Array($0.utf8) }
            self.field = field
        }

        /// Every word of `other` is part of one of these words.
        func covers(_ other: Pattern) -> Bool {
            other.words.allSatisfy { word in words.contains { StatLabel.edits(toFind: word, in: $0) == 0 } }
        }

        func match(in letters: [UInt8]) -> Match? {
            var edits = 0
            for word in words {
                let found = StatLabel.edits(toFind: word, in: letters)
                guard found <= StatLabel.allowedEdits(for: word) else { return nil }
                edits += found
            }
            return Match(pattern: self, edits: edits)
        }
    }

    nonisolated private struct Match {
        let pattern: Pattern
        let edits: Int

        var score: Int { pattern.words.reduce(0) { $0 + $1.count } - 2 * edits }
    }

    /// Short words must be exact; "crit" one letter off is too many other words.
    private static func allowedEdits(for word: [UInt8]) -> Int {
        switch word.count {
        case ..<7: 0
        case ..<12: 1
        default: 2
        }
    }

    /// The fewest single-letter edits that turn `word` into some part of `text` (Sellers).
    static func edits(toFind word: [UInt8], in text: [UInt8]) -> Int {
        guard !word.isEmpty else { return 0 }
        var previous = [Int](repeating: 0, count: text.count + 1)
        var current = previous
        for (row, letter) in word.enumerated() {
            current[0] = row + 1
            for (column, other) in text.enumerated() {
                let substitution = previous[column] + (letter == other ? 0 : 1)
                current[column + 1] = min(substitution, previous[column + 1] + 1, current[column] + 1)
            }
            swap(&previous, &current)
        }
        return previous.min() ?? word.count
    }

    private static let patterns: [Pattern] = [
        Pattern(["weapon", "damage"], .weaponDamage),
        Pattern(["waffenschaden"], .weaponDamage),
        Pattern(["critical", "chance"], .critChance),
        Pattern(["crit", "chance"], .critChance),
        Pattern(["kritisch", "chance"], .critChance),
        Pattern(["krit", "chance"], .critChance),
        Pattern(["trefferchance"], .critChance),
        Pattern(["critical", "damage"], .critDamage),
        Pattern(["crit", "damage"], .critDamage),
        Pattern(["kritisch", "schaden"], .critDamage),
        Pattern(["krit", "schaden"], .critDamage),
        Pattern(["trefferschaden"], .critDamage),
        Pattern(["headshot", "damage"], .headshotDamage),
        Pattern(["headshot"], .headshotDamage),
        Pattern(["kopfschuss", "schaden"], .headshotDamage),
        Pattern(["kopfschuss"], .headshotDamage),
        Pattern(["damage", "armor"], .damageToArmor),
        Pattern(["damage", "armour"], .damageToArmor),
        Pattern(["schaden", "rustung"], .damageToArmor),
        Pattern(["damage", "health"], .damageToHealth),
        Pattern(["schaden", "gesundheit"], .damageToHealth),
        Pattern(["damage", "cover"], .damageToTargetOutOfCover),
        Pattern(["outofcover"], .damageToTargetOutOfCover),
        Pattern(["schaden", "deckung"], .damageToTargetOutOfCover),
        Pattern(["deckung"], .damageToTargetOutOfCover),
        Pattern(["rpm"], .rpm),
        Pattern(["rateoffire"], .rpm),
        Pattern(["firerate"], .rpm),
        Pattern(["feuerrate"], .rpm),
        Pattern(["schuss", "minute"], .rpm),
        Pattern(["magazin"], .magazineSize),
        Pattern(["magsize"], .magazineSize),
        Pattern(["reload"], .reloadSeconds),
        Pattern(["nachlade"], .reloadSeconds),
        // Stats the scan leaves alone, listed so their labels don't read as weapon damage.
        Pattern(["total", "weapon", "damage"], nil),
        Pattern(["total", "damage"], nil),
        Pattern(["gesamtwaffenschaden"], nil),
        Pattern(["gesamt", "schaden"], nil),
        Pattern(["skill", "damage"], nil),
        Pattern(["fertigkeit"], nil),
        Pattern(["damage", "second"], nil),
        Pattern(["schaden", "sekunde"], nil),
    ]

    /// Only when nothing more specific matched: the large weapon damage number may just say "Damage".
    private static let genericWeaponDamage: [Pattern] = [
        Pattern(["damage"], .weaponDamage),
        Pattern(["schaden"], .weaponDamage),
    ]
}
