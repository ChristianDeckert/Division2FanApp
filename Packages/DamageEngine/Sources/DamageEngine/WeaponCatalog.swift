import Foundation

/// A gun with the base stats the calculator fills in. Generated from div2hub/game-data by
/// `Scripts/import_weapons.py`; names are unique within a class.
public struct Weapon: Codable, Sendable, Hashable, Identifiable {
    public enum Rarity: String, Codable, Sendable {
        case regular
        case named
        case exotic
    }

    public let name: String
    public let weaponClass: WeaponClass
    public let rarity: Rarity
    public let rpm: Double
    public let magazineSize: Double
    /// Zero for guns that never reload (Bullet King).
    public let reloadSeconds: Double

    public var id: String { "\(weaponClass.rawValue)/\(name)" }

    /// The base stats `input` no longer holds: rate of fire, magazine size or reload time.
    public func editedFields(in input: DamageInput) -> [InputField] {
        let baseStats: [(field: InputField, value: Double)] = [
            (.rpm, rpm), (.magazineSize, magazineSize), (.reloadSeconds, reloadSeconds),
        ]
        return baseStats.filter { input[$0.field] != $0.value }.map(\.field)
    }
}

public struct WeaponCatalog: Codable, Sendable {
    public struct Source: Codable, Sendable, Hashable {
        public let title: String
        public let url: URL
    }

    public enum LoadError: Error {
        case missingResource
    }

    public let dataDate: String
    public let source: Source
    public let weapons: [Weapon]

    public static func bundled() throws -> WeaponCatalog {
        guard let url = Bundle.module.url(forResource: "weapons", withExtension: "json") else {
            throw LoadError.missingResource
        }
        return try JSONDecoder().decode(WeaponCatalog.self, from: Data(contentsOf: url))
    }

    public func weapons(of weaponClass: WeaponClass) -> [Weapon] {
        weapons.filter { $0.weaponClass == weaponClass }
    }

    public func weapon(named name: String, of weaponClass: WeaponClass) -> Weapon? {
        weapons.first { $0.weaponClass == weaponClass && $0.name == name }
    }
}
