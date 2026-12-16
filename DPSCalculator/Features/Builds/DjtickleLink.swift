import Compression
import DamageEngine
import Foundation
import OSLog

/// Reads the payload of a djtickle calculator link without fetching anything from djtickle.
/// Its client script writes the page state into the URL fragment, either as
/// `#b=<base64 of the UTF-8 JSON>` or as `#z=<base64url of the raw-DEFLATE-compressed JSON>`.
/// The JSON is `{ m: mode, t: tab, b: { A: {…}, B: {…} }, hs: headshot rate, ac: accuracy }`.
nonisolated enum DjtickleLink {
    static func containsPayload(_ text: String) -> Bool {
        fragmentEntry(in: text) != nil
    }

    static func payload(from link: String) throws(BuildImportError) -> [String: JSONValue] {
        guard let entry = fragmentEntry(in: link) else { throw .notALink }
        guard let encoded = Base64URL.decode(entry.value) else { throw .unreadableData }
        let json: Data
        if entry.key == "z" {
            guard let inflated = RawDeflate.inflate(encoded) else { throw .unreadableData }
            json = inflated
        } else {
            json = encoded
        }
        do {
            guard case let .object(payload) = try JSONDecoder().decode(JSONValue.self, from: json) else {
                throw BuildImportError.unreadableData
            }
            return payload
        } catch {
            BuildImporter.logger.error("djtickle payload is unreadable: \(error.localizedDescription, privacy: .public)")
            throw .unreadableData
        }
    }

    /// The `b=` or `z=` entry of the fragment.
    private static func fragmentEntry(in link: String) -> (key: String, value: String)? {
        guard let hash = link.firstIndex(of: "#") else { return nil }
        for part in link[link.index(after: hash)...].split(separator: "&") {
            guard let equals = part.firstIndex(of: "=") else { continue }
            let key = String(part[..<equals])
            if key == "b" || key == "z" {
                return (key, String(part[part.index(after: equals)...]))
            }
        }
        return nil
    }
}

/// Raw DEFLATE (RFC 1951), the format of the browser's `CompressionStream("deflate-raw")`.
/// Apple's COMPRESSION_ZLIB is raw DEFLATE without the zlib header.
nonisolated enum RawDeflate {
    /// A build is a few kilobytes at most; anything larger is not a build link.
    static let maximumSize = 1 << 20

    static func inflate(_ data: Data) -> Data? {
        guard !data.isEmpty else { return nil }
        var capacity = 16 * 1024
        while capacity <= maximumSize {
            var output = Data(count: capacity)
            let written = output.withUnsafeMutableBytes { destination in
                data.withUnsafeBytes { source in
                    guard let destinationBase = destination.baseAddress, let sourceBase = source.baseAddress else { return 0 }
                    return compression_decode_buffer(
                        destinationBase.assumingMemoryBound(to: UInt8.self), capacity,
                        sourceBase.assumingMemoryBound(to: UInt8.self), data.count,
                        nil, COMPRESSION_ZLIB
                    )
                }
            }
            if written == 0 { return nil }
            // A full buffer may mean the output was cut off: try again with more room.
            if written < capacity { return output.prefix(written) }
            capacity *= 4
        }
        return nil
    }
}

/// Any JSON value. djtickle writes numbers and flags as JSON numbers, booleans or strings.
nonisolated enum JSONValue: Decodable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    /// `null` or an empty string: djtickle's way of saying a field is not set.
    var isBlank: Bool {
        switch self {
        case .null: true
        case let .string(text): text.trimmingCharacters(in: .whitespaces).isEmpty
        default: false
        }
    }

    private static let offWords: Set<String> = ["", "0", "false", "no", "off", "none"]

    /// Off, zero or "none": a setting that changes nothing.
    var isOff: Bool {
        switch self {
        case .null, .bool(false), .number(0): true
        case let .string(text): Self.offWords.contains(text.trimmingCharacters(in: .whitespaces).lowercased())
        default: false
        }
    }

    var number: Double? {
        switch self {
        case let .number(value):
            return value.isFinite ? value : nil
        case let .string(text):
            let digits = text.replacingOccurrences(of: "%", with: "")
            return NumericParsing.parse(digits, locale: Locale(identifier: "en_US_POSIX"))
        default:
            return nil
        }
    }

    var flag: Bool? {
        switch self {
        case let .bool(value):
            return value
        case let .number(value) where value == 0 || value == 1:
            return value == 1
        case let .string(text):
            let word = text.trimmingCharacters(in: .whitespaces).lowercased()
            if ["true", "1", "yes", "on"].contains(word) { return true }
            if ["false", "0", "no", "off"].contains(word) { return false }
            return nil
        default:
            return nil
        }
    }

    /// The value as shown in the list of what was not imported.
    var displayText: String {
        switch self {
        case .null: "null"
        case let .bool(value): String(value)
        case let .number(value): value.formatted(.number.grouping(.never).precision(.fractionLength(0...4)))
        case let .string(text): text
        case .array: "[…]"
        case .object: "{…}"
        }
    }
}

/// The packed keys of a djtickle build object.
nonisolated enum DjtickleField: String, CaseIterable, Sendable {
    case weaponClass = "a"
    case standardGun = "d"
    case exoticGun = "b"
    case namedGun = "c"
    case buildName = "B"
    case weaponDamage = "e"
    case critChance = "f"
    case critDamage = "g"
    case headshotDamage = "h"
    case damageToArmor = "D"
    case damageToHealth = "H"
    case reloadTime = "i"
    case magazineSize = "j"
    case rpm = "k"
    case outOfCoverOption = "o"
    case gunOutOfCover = "l"
    case gunOutOfCoverValue = "n"
    case extraOutOfCover = "Z"
    case targetOutOfCover = "C"
    case gearSet = "p"
    case gearSetChest = "P"
    case gearSetBackpack = "Q"
    case chestTalent = "q"
    case chestTalentPerfect = "r"
    case backpackTalent = "s"
    case backpackTalentPerfect = "u"
    case weaponTalent = "v"
    case weaponTalentPerfect = "w"
    case secondWeaponTalent = "V"
    case secondWeaponTalentPerfect = "W"
    case exoticGear = "x"
    case coyoteRange = "y"
    case echo = "E"
    case paradox = "F"
    case overdrive = "K"
    case headshotRate = "L"
    case accuracy = "B3"
    case extraTotalWeaponDamage = "O"
    case extraRateOfFire = "R"
    case extraCritChance = "S"
    case extraCritDamage = "T"
    case extraHeadshotDamage = "U"
    case extraDamageToArmor = "X"
    case extraMagazineSize = "A1"
    case extraReloadSpeed = "A2"
    case otherDamage = "A3"
}
