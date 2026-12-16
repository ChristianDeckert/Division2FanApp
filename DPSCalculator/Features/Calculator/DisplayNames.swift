import DamageEngine
import SwiftUI

extension InputField {
    var title: LocalizedStringResource {
        switch self {
        case .weaponDamage: "Weapon damage"
        case .rpm: "Rate of fire"
        case .magazineSize: "Magazine size"
        case .reloadSeconds: "Reload time"
        case .critChance: "Critical hit chance"
        case .critDamage: "Critical hit damage"
        case .headshotDamage: "Headshot damage"
        case .damageToArmor: "Damage to armor"
        case .damageToHealth: "Damage to health"
        case .damageToTargetOutOfCover: "Damage to target out of cover"
        case .weaponDamageBonusOnCard: "Weapon damage bonus on card"
        case .totalWeaponDamage: "Extra total weapon damage"
        case .amplifiedDamage: "Extra amplified damage"
        case .accuracy: "Accuracy"
        case .headshotRate: "Headshot rate"
        case .armorShare: "Hits on armor"
        case .outOfCoverShare: "Target out of cover"
        }
    }

    var unit: String {
        switch self {
        case .weaponDamage, .magazineSize: ""
        case .rpm: "RPM"
        case .reloadSeconds: "s"
        default: "%"
        }
    }

    /// A value with its unit, as summaries show it: "30 %", "2.17 s", "650 RPM".
    func valueText(_ value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...2)))
        return unit.isEmpty ? number : "\(number)\u{00A0}\(unit)"
    }

    // Keep the statement form with `return`: as a switch expression returning an Optional,
    // string extraction only picks up the first case and the other hints go untranslated.
    var hint: LocalizedStringResource? {
        switch self {
        case .weaponDamage:
            return "The large damage number on the Weapon Stats page."
        case .critDamage:
            return "As shown in game, including the 25\u{00A0}% base."
        case .headshotDamage:
            return "As shown in game, including the weapon's built-in bonus."
        case .reloadSeconds:
            return "Reload from empty."
        case .weaponDamageBonusOnCard:
            return "Your weapon damage pool. Only needed for conditional weapon damage talents."
        case .totalWeaponDamage:
            return "Anything not in the modifier list."
        case .amplifiedDamage:
            return "Anything not in the modifier list."
        case .accuracy:
            return "Share of shots that hit."
        case .headshotRate:
            return "Share of hits that are headshots."
        case .armorShare:
            return "Used by Mixed fight."
        case .outOfCoverShare:
            return "Used by Mixed fight."
        default:
            return nil
        }
    }

    var sliderRange: ClosedRange<Double>? {
        switch self {
        case .critChance, .accuracy, .headshotRate, .armorShare, .outOfCoverShare: 0...100
        default: nil
        }
    }

    var allowsDecimals: Bool {
        switch self {
        case .rpm, .magazineSize: false
        default: true
        }
    }

    static let weaponGroup: [InputField] = [.weaponDamage, .rpm, .magazineSize, .reloadSeconds]
    static let critGroup: [InputField] = [.critChance, .critDamage, .headshotDamage]
    static let bonusGroup: [InputField] = [
        .damageToArmor, .damageToHealth, .damageToTargetOutOfCover,
        .totalWeaponDamage, .amplifiedDamage, .weaponDamageBonusOnCard,
    ]
    static let scenarioGroup: [InputField] = [.accuracy, .headshotRate, .armorShare, .outOfCoverShare]
    static let displayOrder = weaponGroup + critGroup + bonusGroup + scenarioGroup
}

extension InputIssue.Problem {
    var message: LocalizedStringResource {
        switch self {
        case .mustBePositive: "Must be greater than 0."
        case let .outOfRange(range) where range.upperBound >= Double(Int.max):
            "Must be at least \(Int(range.lowerBound))."
        case let .outOfRange(range): "Must be between \(Int(range.lowerBound)) and \(Int(range.upperBound))."
        case .notANumber: "Enter a number."
        }
    }
}

extension Target {
    var title: LocalizedStringResource {
        switch self {
        case .armorInCover: "Armor · in cover"
        case .armorOutOfCover: "Armor · out of cover"
        case .healthInCover: "Health · in cover"
        case .healthOutOfCover: "Health · out of cover"
        case .mixed: "Mixed fight"
        }
    }

    var chipTitle: LocalizedStringResource {
        switch layer {
        case .armor: "Armor"
        case .health: "Health"
        case nil: "Mixed fight"
        }
    }

    var chipSubtitle: LocalizedStringResource? {
        switch isOutOfCover {
        case true:
            return "Out of cover"
        case false:
            return "In cover"
        case nil:
            return nil
        }
    }

    var systemImage: String {
        switch layer {
        case .armor: "shield.fill"
        case .health: "heart.fill"
        case nil: "chart.pie.fill"
        }
    }

    var accent: Color {
        switch layer {
        case .armor: .armorAccent
        case .health: .healthAccent
        case nil: .shdOrange
        }
    }
}

extension WeaponClass {
    var title: LocalizedStringResource {
        switch self {
        case .assaultRifle: "Assault rifle"
        case .submachineGun: "SMG"
        case .lightMachineGun: "LMG"
        case .rifle: "Rifle"
        case .marksmanRifle: "Marksman rifle"
        case .shotgun: "Shotgun"
        case .pistol: "Pistol"
        }
    }
}

extension Bucket {
    /// In-game abbreviations; not translated.
    var badge: String {
        switch self {
        case .weaponDamage: "WD"
        case .totalWeaponDamage: "TWD"
        case .amplified: "AMP"
        case .critChance: "CHC"
        case .critDamage: "CHD"
        case .headshotDamage: "HSD"
        case .damageToArmor: "DtA"
        case .damageToHealth: "DtH"
        case .damageToTargetOutOfCover: "DtTOC"
        case .rateOfFire: "RoF"
        case .magazineSize: "MAG"
        case .reloadSpeed: "RLD"
        case .magazineRefillChance: "REFILL"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .weaponDamage: "Weapon damage"
        case .totalWeaponDamage: "Total weapon damage"
        case .amplified: "Amplified damage"
        case .critChance: "Critical hit chance"
        case .critDamage: "Critical hit damage"
        case .headshotDamage: "Headshot damage"
        case .damageToArmor: "Damage to armor"
        case .damageToHealth: "Damage to health"
        case .damageToTargetOutOfCover: "Damage to target out of cover"
        case .rateOfFire: "Rate of fire"
        case .magazineSize: "Magazine size"
        case .reloadSpeed: "Reload speed"
        case .magazineRefillChance: "Chance to refill 2 rounds"
        }
    }
}

extension OverdriveEvent {
    var title: LocalizedStringResource {
        switch self {
        case .none: "No event"
        case .redline: "Redline"
        case .deadeye: "Deadeye"
        case .vanguard: "Vanguard"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .none:
            "Pick the overdrive event that is running to add its bonuses."
        case .redline:
            "Adds the event bonuses: +25\u{00A0}% crit chance, +50\u{00A0}% crit damage, +25\u{00A0}% magazine size and reload speed, crit chance cap 85\u{00A0}%. Enter your stats without them."
        case .deadeye:
            "Adds the event bonuses: +60\u{00A0}% headshot damage, +30\u{00A0}% weapon damage. Enter your stats without them."
        case .vanguard:
            "Adds the event bonus: +50\u{00A0}% reload speed. Enter your stats without it."
        }
    }
}

extension ModifierDefinition.Kind {
    var title: LocalizedStringResource {
        switch self {
        case .weaponTalent: "Weapon talents"
        case .gearTalent: "Gear talents"
        case .gearSet: "Gear sets"
        case .exoticWeapon: "Exotic weapons"
        case .exoticGear: "Exotic gear"
        case .augment: "Augments"
        }
    }
}

extension GearSlot {
    /// Why a modifier had to make way, as in "Vigilance was switched off: one backpack talent".
    var limit: LocalizedStringResource {
        switch self {
        case .exoticArmor: "one exotic armor piece"
        case .gearSet: "one 4-piece gear set"
        case .weaponTalent: "one talent per weapon"
        case .chest: "one chest talent"
        case .backpack: "one backpack talent"
        }
    }
}

extension CalculatorStore.SlotReplacement {
    var message: LocalizedStringResource {
        "\(modifierName) was switched off: \(slot.limit)"
    }
}

extension Weapon.Rarity {
    // Keep the statement form with `return`; see `InputField.hint`.
    var badgeTitle: LocalizedStringResource? {
        switch self {
        case .regular:
            return nil
        case .named:
            return "Named"
        case .exotic:
            return "Exotic"
        }
    }
}

extension BreakdownStep.Kind {
    var title: LocalizedStringResource {
        switch self {
        case .weaponDamage: "Weapon damage"
        case .conditionalWeaponDamage: "Conditional weapon damage"
        case .totalWeaponDamage: "Total weapon damage"
        case .amplified: "Amplified damage"
        case .armorOrHealth: "Damage to armor / health"
        case .outOfCover: "Target out of cover"
        case .critsHeadshotsAndConditional: "Crits, headshots & conditional effects"
        }
    }
}

extension Double {
    var damageText: String {
        formatted(.number.precision(.fractionLength(0)))
    }

    var multiplierText: String {
        "× " + formatted(.number.precision(.fractionLength(2)))
    }

    var percentChangeText: String {
        formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always()))
    }

    /// Effective magazines can be fractional (e.g. 37.5 rounds with Redline).
    var roundsText: String {
        formatted(.number.precision(.fractionLength(0...1)))
    }

    var secondsText: String {
        formatted(.number.precision(.fractionLength(1))) + "\u{00A0}s"
    }

    /// Gun reload times have up to two decimals (1.91 s).
    var reloadText: String {
        formatted(.number.precision(.fractionLength(0...2))) + "\u{00A0}s"
    }
}
