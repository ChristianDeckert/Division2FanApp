import Foundation

/// The stats a player enters. All percentages are percent points (`30` means 30 %) and are the
/// totals shown on the in-game Weapon Stats page, read outside of combat. Crit damage therefore
/// already includes the 25 % base, and headshot damage includes the weapon's built-in bonus.
public struct DamageInput: Codable, Sendable, Hashable {
    public var weaponClass: WeaponClass
    public var weaponDamage: Double
    public var rpm: Double
    public var magazineSize: Double
    public var reloadSeconds: Double

    public var critChance: Double
    public var critDamage: Double
    public var headshotDamage: Double

    public var damageToArmor: Double
    public var damageToHealth: Double
    public var damageToTargetOutOfCover: Double
    /// The weapon damage pool already baked into `weaponDamage`. Only needed to rescale
    /// conditional weapon damage talents, which join that same additive pool.
    public var weaponDamageBonusOnCard: Double
    public var totalWeaponDamage: Double
    public var amplifiedDamage: Double

    public var headshotRate: Double
    public var armorShare: Double
    public var outOfCoverShare: Double

    public init(
        weaponClass: WeaponClass,
        weaponDamage: Double,
        rpm: Double,
        magazineSize: Double,
        reloadSeconds: Double,
        critChance: Double = 0,
        critDamage: Double = 25,
        headshotDamage: Double = 0,
        damageToArmor: Double = 0,
        damageToHealth: Double = 0,
        damageToTargetOutOfCover: Double = 0,
        weaponDamageBonusOnCard: Double = 0,
        totalWeaponDamage: Double = 0,
        amplifiedDamage: Double = 0,
        headshotRate: Double = 0,
        armorShare: Double = 60,
        outOfCoverShare: Double = 70
    ) {
        self.weaponClass = weaponClass
        self.weaponDamage = weaponDamage
        self.rpm = rpm
        self.magazineSize = magazineSize
        self.reloadSeconds = reloadSeconds
        self.critChance = critChance
        self.critDamage = critDamage
        self.headshotDamage = headshotDamage
        self.damageToArmor = damageToArmor
        self.damageToHealth = damageToHealth
        self.damageToTargetOutOfCover = damageToTargetOutOfCover
        self.weaponDamageBonusOnCard = weaponDamageBonusOnCard
        self.totalWeaponDamage = totalWeaponDamage
        self.amplifiedDamage = amplifiedDamage
        self.headshotRate = headshotRate
        self.armorShare = armorShare
        self.outOfCoverShare = outOfCoverShare
    }

    public static let example = DamageInput(
        weaponClass: .assaultRifle,
        weaponDamage: 5000,
        rpm: 650,
        magazineSize: 30,
        reloadSeconds: 2.17,
        critChance: 30,
        critDamage: 80,
        headshotDamage: 110,
        damageToArmor: 8,
        damageToHealth: 5,
        damageToTargetOutOfCover: 10
    )

    public subscript(field: InputField) -> Double {
        get { self[keyPath: field.keyPath] }
        set { self[keyPath: field.keyPath] = newValue }
    }
}

public enum InputField: String, CaseIterable, Codable, Sendable, Identifiable {
    case weaponDamage
    case rpm
    case magazineSize
    case reloadSeconds
    case critChance
    case critDamage
    case headshotDamage
    case damageToArmor
    case damageToHealth
    case damageToTargetOutOfCover
    case weaponDamageBonusOnCard
    case totalWeaponDamage
    case amplifiedDamage
    case headshotRate
    case armorShare
    case outOfCoverShare

    public var id: String { rawValue }

    var keyPath: WritableKeyPath<DamageInput, Double> {
        switch self {
        case .weaponDamage: \.weaponDamage
        case .rpm: \.rpm
        case .magazineSize: \.magazineSize
        case .reloadSeconds: \.reloadSeconds
        case .critChance: \.critChance
        case .critDamage: \.critDamage
        case .headshotDamage: \.headshotDamage
        case .damageToArmor: \.damageToArmor
        case .damageToHealth: \.damageToHealth
        case .damageToTargetOutOfCover: \.damageToTargetOutOfCover
        case .weaponDamageBonusOnCard: \.weaponDamageBonusOnCard
        case .totalWeaponDamage: \.totalWeaponDamage
        case .amplifiedDamage: \.amplifiedDamage
        case .headshotRate: \.headshotRate
        case .armorShare: \.armorShare
        case .outOfCoverShare: \.outOfCoverShare
        }
    }

    public var allowedRange: ClosedRange<Double> {
        switch self {
        case .headshotRate, .armorShare, .outOfCoverShare, .critChance: 0...100
        default: 0...Double.greatestFiniteMagnitude
        }
    }

    public var mustBePositive: Bool {
        switch self {
        case .weaponDamage, .rpm, .magazineSize: true
        default: false
        }
    }
}

public struct InputIssue: Hashable, Sendable {
    public enum Problem: Hashable, Sendable {
        case mustBePositive
        case outOfRange(ClosedRange<Double>)
        case notANumber
    }

    public let field: InputField
    public let problem: Problem
}

public struct InvalidInputError: Error, Hashable, Sendable {
    public let issues: [InputIssue]
}

extension DamageInput {
    public var issues: [InputIssue] {
        InputField.allCases.compactMap { field in
            let value = self[field]
            if !value.isFinite { return InputIssue(field: field, problem: .notANumber) }
            if field.mustBePositive, value <= 0 { return InputIssue(field: field, problem: .mustBePositive) }
            if !field.allowedRange.contains(value) {
                return InputIssue(field: field, problem: .outOfRange(field.allowedRange))
            }
            return nil
        }
    }
}

public struct ModelOptions: Codable, Sendable, Hashable {
    public static let standardCritChanceCap: Double = 60
    public static let redlineCritChanceCap: Double = 85

    /// The Redline overdrive event's bonuses. Like djtickle's calculator, they are applied on
    /// top of the entered stats, so stats are entered without them.
    public static let redlineBonuses: [Bucket: Double] = [
        .critChance: 25,
        .critDamage: 50,
        .magazineSize: 25,
        .reloadSpeed: 25,
    ]

    public var redlineOverdrive: Bool
    /// Most community sources multiply total weapon damage separately; some fold it into the
    /// weapon damage pool. Kept switchable until the game settles it.
    public var totalWeaponDamageIsSeparateMultiplier: Bool

    public init(redlineOverdrive: Bool = false, totalWeaponDamageIsSeparateMultiplier: Bool = true) {
        self.redlineOverdrive = redlineOverdrive
        self.totalWeaponDamageIsSeparateMultiplier = totalWeaponDamageIsSeparateMultiplier
    }

    public var critChanceCap: Double {
        redlineOverdrive ? Self.redlineCritChanceCap : Self.standardCritChanceCap
    }

    func eventBonus(_ bucket: Bucket) -> Double {
        redlineOverdrive ? Self.redlineBonuses[bucket, default: 0] : 0
    }
}
