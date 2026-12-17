import Foundation

public enum Bucket: String, Codable, Sendable, CaseIterable {
    case weaponDamage
    case totalWeaponDamage
    case amplified
    case critChance
    case critDamage
    case headshotDamage
    case damageToArmor
    case damageToHealth
    case damageToTargetOutOfCover
    case rateOfFire
    case magazineSize
    case reloadSpeed
    /// Chance in percent that a fired bullet puts two rounds back into the magazine (Paradox).
    case magazineRefillChance

    /// Buckets that change how often or how long you fire, not what a single hit deals.
    /// A per-hit condition cannot apply to them.
    public var isPerHit: Bool {
        switch self {
        case .critChance, .rateOfFire, .magazineSize, .reloadSpeed, .magazineRefillChance: false
        default: true
        }
    }
}

public enum HitCondition: String, Codable, Sendable, CaseIterable {
    case always
    case headshotOnly
    case vsArmor
    case vsHealth
    case outOfCoverOnly
}

public struct Effect: Codable, Sendable, Hashable {
    public let bucket: Bucket
    public let value: Double
    public let condition: HitCondition
    public let scalesWithStacks: Bool

    public init(bucket: Bucket, value: Double, condition: HitCondition = .always, scalesWithStacks: Bool = true) {
        self.bucket = bucket
        self.value = value
        self.condition = condition
        self.scalesWithStacks = scalesWithStacks
    }

    private enum CodingKeys: String, CodingKey {
        case bucket, value, condition, scalesWithStacks
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bucket = try container.decode(Bucket.self, forKey: .bucket)
        value = try container.decode(Double.self, forKey: .value)
        condition = try container.decodeIfPresent(HitCondition.self, forKey: .condition) ?? .always
        scalesWithStacks = try container.decodeIfPresent(Bool.self, forKey: .scalesWithStacks) ?? true
    }
}

/// One way to run a modifier: "Normal"/"Perfect" for talents, "4-piece"/"+ chest"/... for gear
/// sets. Each variant carries its own values because upgrades change both value and stack cap.
public struct ModifierVariant: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let label: String
    public let effects: [Effect]
    public let maxStacks: Int
    /// The loadout slots this variant takes. Variants of one modifier can differ: a gear set's
    /// "+ chest" also takes the chest talent slot.
    public let occupies: [GearSlot]

    public init(id: String, label: String, effects: [Effect], maxStacks: Int = 1, occupies: [GearSlot]) {
        self.id = id
        self.label = label
        self.effects = effects
        self.maxStacks = maxStacks
        self.occupies = occupies
    }

    public var isStacking: Bool { maxStacks > 1 }
}

public struct ModifierDefinition: Codable, Sendable, Hashable, Identifiable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        case weaponTalent
        case gearTalent
        case gearSet
        case exoticWeapon
        case exoticGear
        case augment
    }

    public enum Confidence: String, Codable, Sendable {
        case official
        case community
        case disputed
    }

    public let id: String
    public let name: String
    public let kind: Kind
    public let summary: String
    public let stackLabel: String?
    /// Typical stack count when switched on; maximum when absent. Set where the maximum is
    /// rarely held for long (e.g. Optimist scales over the magazine).
    public let defaultStacks: Int?
    public let variants: [ModifierVariant]
    public let weaponClasses: [WeaponClass]?
    public let patch: String
    public let sourceIDs: [String]
    public let confidence: Confidence
    public let note: String?
    /// Entries for other parts of the same item that are active at the same time (Memento's
    /// trophies and its short-term buff). They share slots without replacing each other.
    public let combinesWith: [String]?
    /// How the stacks build up during continuous fire, for `DamageTimeline`. Without one, the
    /// selected stacks apply from the first shot.
    public let ramp: StackRamp?

    public var defaultVariant: ModifierVariant { variants[0] }

    public func variant(id: String) -> ModifierVariant? {
        variants.first { $0.id == id }
    }

    public func initialStacks(for variant: ModifierVariant) -> Int {
        min(defaultStacks ?? variant.maxStacks, variant.maxStacks)
    }

    public var primaryBucket: Bucket { defaultVariant.effects[0].bucket }

    public func applies(to weaponClass: WeaponClass) -> Bool {
        weaponClasses?.contains(weaponClass) ?? true
    }

    public func combines(with other: ModifierDefinition) -> Bool {
        combinesWith?.contains(other.id) == true
    }
}

/// What the app persists: a modifier id, the chosen variant and its stack count.
public struct ModifierSelection: Codable, Sendable, Hashable, Identifiable {
    public let modifierID: String
    public var variantID: String
    public var stacks: Int

    public var id: String { modifierID }

    public init(modifierID: String, variantID: String, stacks: Int) {
        self.modifierID = modifierID
        self.variantID = variantID
        self.stacks = stacks
    }
}

/// A selection resolved against the catalog, ready for the engine.
public struct ActiveModifier: Sendable, Hashable {
    public let definition: ModifierDefinition
    public let variant: ModifierVariant
    public let stacks: Int

    public init(definition: ModifierDefinition, variant: ModifierVariant, stacks: Int) {
        self.definition = definition
        self.variant = variant
        self.stacks = variant.isStacking ? min(max(stacks, 0), variant.maxStacks) : 1
    }

    /// `stacks` can be fractional: the timeline uses the expected stack count while it builds up.
    func value(of effect: Effect, stacks: Double) -> Double {
        effect.scalesWithStacks ? effect.value * stacks : effect.value
    }
}

/// How a stacking modifier gains stacks while firing. The timeline caps the stacks at the ones
/// the user selected and keeps them through reloads (decay is not modeled).
public struct StackRamp: Codable, Sendable, Hashable {
    public enum Trigger: String, Codable, Sendable, CaseIterable {
        /// Every shot fired, hit or miss.
        case shot
        case hit
        case crit
        case headshot
        /// Every completed reload.
        case reload
        /// Every hit before the last completed reload: stacks gathered while firing that only pay
        /// out on reload (Breaking Point).
        case reloadedHit
        /// Every second since the first shot, reloads included.
        case second
        /// Every second spent firing; reloads pause it.
        case firingSecond
    }

    public let per: Trigger
    /// Stacks gained per trigger. Below 1 when several triggers make one stack.
    public let amount: Double

    public init(per: Trigger, amount: Double) {
        self.per = per
        self.amount = amount
    }
}
