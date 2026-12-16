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
        case .critChance, .headshotRate, .armorShare, .outOfCoverShare: 0...100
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
    static let scenarioGroup: [InputField] = [.headshotRate, .armorShare, .outOfCoverShare]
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
}
