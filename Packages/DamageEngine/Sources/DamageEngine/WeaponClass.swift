import Foundation

public enum WeaponClass: String, CaseIterable, Codable, Sendable, Identifiable {
    case assaultRifle
    case submachineGun
    case lightMachineGun
    case rifle
    case marksmanRifle
    case shotgun
    case pistol

    public var id: String { rawValue }

    public var profile: WeaponClassProfile {
        switch self {
        case .assaultRifle:
            WeaponClassProfile(rpm: 700, magazineSize: 30, reloadSeconds: 2.17, builtInHeadshotDamage: 55,
                               secondCore: StatBonus(bucket: .damageToHealth, value: 21))
        case .submachineGun:
            WeaponClassProfile(rpm: 800, magazineSize: 30, reloadSeconds: 1.79, builtInHeadshotDamage: 50,
                               secondCore: StatBonus(bucket: .critChance, value: 21))
        case .lightMachineGun:
            WeaponClassProfile(rpm: 700, magazineSize: 100, reloadSeconds: 3.85, builtInHeadshotDamage: 65,
                               secondCore: StatBonus(bucket: .damageToTargetOutOfCover, value: 12))
        case .rifle:
            WeaponClassProfile(rpm: 320, magazineSize: 20, reloadSeconds: 2.45, builtInHeadshotDamage: 80,
                               secondCore: StatBonus(bucket: .critDamage, value: 34))
        case .marksmanRifle:
            WeaponClassProfile(rpm: 60, magazineSize: 7, reloadSeconds: 3.98, builtInHeadshotDamage: 0,
                               secondCore: StatBonus(bucket: .headshotDamage, value: 111))
        case .shotgun:
            WeaponClassProfile(rpm: 160, magazineSize: 7, reloadSeconds: 3.34, builtInHeadshotDamage: 45,
                               secondCore: StatBonus(bucket: .damageToArmor, value: 12))
        case .pistol:
            WeaponClassProfile(rpm: 330, magazineSize: 10, reloadSeconds: 1.99, builtInHeadshotDamage: 100,
                               secondCore: nil)
        }
    }
}

/// Typical values for a weapon class. RPM, magazine and reload are medians over the regular
/// (non-named, non-exotic) weapons in div2hub/game-data as of 2026-11-27; cores and built-in
/// headshot damage are as of Y8S3.2. They only pre-fill inputs and hints: the engine never adds
/// `builtInHeadshotDamage` or `secondCore` to the entered stats, because the in-game Stats page
/// totals already contain them.
public struct WeaponClassProfile: Sendable, Hashable {
    public let rpm: Double
    public let magazineSize: Double
    public let reloadSeconds: Double
    public let builtInHeadshotDamage: Double
    public let secondCore: StatBonus?
    public let firstCoreWeaponTypeDamage: Double = 15

    public init(rpm: Double, magazineSize: Double, reloadSeconds: Double, builtInHeadshotDamage: Double,
                secondCore: StatBonus?) {
        self.rpm = rpm
        self.magazineSize = magazineSize
        self.reloadSeconds = reloadSeconds
        self.builtInHeadshotDamage = builtInHeadshotDamage
        self.secondCore = secondCore
    }
}

public struct StatBonus: Sendable, Hashable {
    public let bucket: Bucket
    public let value: Double
}
