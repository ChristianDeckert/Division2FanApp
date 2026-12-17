import Foundation

/// The stats a player enters. All percentages are percent points (`30` means 30 %) and are the
/// totals shown on the in-game Weapon Stats page, read outside of combat. Crit damage therefore
/// already includes the 25 % base, and headshot damage includes the weapon's built-in bonus.
public struct DamageInput: Codable, Sendable, Hashable {
    public var weaponClass: WeaponClass
    /// The gun from `WeaponCatalog` whose base stats were filled in, `nil` when none was picked.
    public var weaponName: String?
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

    /// Share of shots that hit. Scales DPS and magazine damage, not the damage of a hit.
    public var accuracy: Double
    public var headshotRate: Double
    public var armorShare: Double
    public var outOfCoverShare: Double

    public init(
        weaponClass: WeaponClass,
        weaponName: String? = nil,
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
        accuracy: Double = 100,
        headshotRate: Double = 0,
        armorShare: Double = 60,
        outOfCoverShare: Double = 70
    ) {
        self.weaponClass = weaponClass
        self.weaponName = weaponName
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
        self.accuracy = accuracy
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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weaponClass = try container.decode(WeaponClass.self, forKey: .weaponClass)
        // Builds 11 and 12 had no gun picker: their state means no gun was picked.
        weaponName = try container.decodeIfPresent(String.self, forKey: .weaponName)
        weaponDamage = try container.decode(Double.self, forKey: .weaponDamage)
        rpm = try container.decode(Double.self, forKey: .rpm)
        magazineSize = try container.decode(Double.self, forKey: .magazineSize)
        reloadSeconds = try container.decode(Double.self, forKey: .reloadSeconds)
        critChance = try container.decode(Double.self, forKey: .critChance)
        critDamage = try container.decode(Double.self, forKey: .critDamage)
        headshotDamage = try container.decode(Double.self, forKey: .headshotDamage)
        damageToArmor = try container.decode(Double.self, forKey: .damageToArmor)
        damageToHealth = try container.decode(Double.self, forKey: .damageToHealth)
        damageToTargetOutOfCover = try container.decode(Double.self, forKey: .damageToTargetOutOfCover)
        weaponDamageBonusOnCard = try container.decode(Double.self, forKey: .weaponDamageBonusOnCard)
        totalWeaponDamage = try container.decode(Double.self, forKey: .totalWeaponDamage)
        amplifiedDamage = try container.decode(Double.self, forKey: .amplifiedDamage)
        // Builds 11 and 12 saved no accuracy; they computed as if every shot hit.
        accuracy = try container.decodeIfPresent(Double.self, forKey: .accuracy) ?? 100
        headshotRate = try container.decode(Double.self, forKey: .headshotRate)
        armorShare = try container.decode(Double.self, forKey: .armorShare)
        outOfCoverShare = try container.decode(Double.self, forKey: .outOfCoverShare)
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
    case accuracy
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
        case .accuracy: \.accuracy
        case .headshotRate: \.headshotRate
        case .armorShare: \.armorShare
        case .outOfCoverShare: \.outOfCoverShare
        }
    }

    public var allowedRange: ClosedRange<Double> {
        switch self {
        case .accuracy, .headshotRate, .armorShare, .outOfCoverShare, .critChance: 0...100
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

    public var overdrive: OverdriveEvent
    /// Most community sources multiply total weapon damage separately; some fold it into the
    /// weapon damage pool. Kept switchable until the game settles it.
    public var totalWeaponDamageIsSeparateMultiplier: Bool

    public init(overdrive: OverdriveEvent = .none, totalWeaponDamageIsSeparateMultiplier: Bool = true) {
        self.overdrive = overdrive
        self.totalWeaponDamageIsSeparateMultiplier = totalWeaponDamageIsSeparateMultiplier
    }

    public var critChanceCap: Double {
        overdrive.critChanceCap ?? Self.standardCritChanceCap
    }

    private enum CodingKeys: String, CodingKey {
        case overdrive
        case totalWeaponDamageIsSeparateMultiplier
        /// Builds 11 and 12 saved a Redline on/off switch instead of `overdrive`.
        case redlineOverdrive
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        totalWeaponDamageIsSeparateMultiplier = try container.decode(
            Bool.self, forKey: .totalWeaponDamageIsSeparateMultiplier
        )
        if let overdrive = try container.decodeIfPresent(OverdriveEvent.self, forKey: .overdrive) {
            self.overdrive = overdrive
        } else {
            overdrive = try container.decode(Bool.self, forKey: .redlineOverdrive) ? .redline : .none
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(overdrive, forKey: .overdrive)
        try container.encode(totalWeaponDamageIsSeparateMultiplier, forKey: .totalWeaponDamageIsSeparateMultiplier)
    }
}

/// A global overdrive event. Like djtickle's calculator, the event's bonuses are applied on top
/// of the entered stats, so stats are entered without them.
public enum OverdriveEvent: String, Codable, Sendable, CaseIterable, Identifiable {
    case none
    case redline
    case deadeye
    case vanguard

    public var id: String { rawValue }

    /// Unconditional bonuses in percent points. Weapon damage joins the additive weapon damage
    /// pool like a conditional weapon damage talent.
    public var bonuses: [Bucket: Double] {
        switch self {
        case .none: [:]
        case .redline: [.critChance: 25, .critDamage: 50, .magazineSize: 25, .reloadSpeed: 25]
        case .deadeye: [.headshotDamage: 60, .weaponDamage: 30]
        case .vanguard: [.reloadSpeed: 50]
        }
    }

    /// The raised crit chance cap during the event, `nil` where the standard cap applies.
    public var critChanceCap: Double? {
        switch self {
        case .redline: 85
        case .none, .deadeye, .vanguard: nil
        }
    }
}
