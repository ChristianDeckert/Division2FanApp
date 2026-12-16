import DamageEngine
import SwiftUI

extension BuildSlot {
    var title: LocalizedStringResource {
        "Build \(rawValue)"
    }
}

extension BuildImportError {
    var message: LocalizedStringResource {
        switch self {
        case .notALink: "This is not a DPS Calculator or djtickle build link."
        case .unreadableData: "The build data in this link can't be read. Copy the whole link and try again."
        case .newerVersion: "This link comes from a newer version of DPS Calculator. Update the app to import it."
        case .noBuilds: "This djtickle link holds no builds."
        }
    }
}

extension ImportNote {
    var message: LocalizedStringResource {
        switch self {
        case let .notImported(field, value):
            "\(field.title): \(value)"
        case let .exoticTalentUnavailable(name):
            "\(name)'s exotic talent is not in the modifier list, so it was not switched on."
        case let .missingStat(field, value):
            "\(field.title) is not in the link; \(value.formatted(.number.precision(.fractionLength(0...2)))) was used."
        case .missingWeaponClass:
            "No known weapon class in the link; assault rifle was used."
        case let .variantUnavailable(name, .perfect):
            "\(name) has no perfect version here; the normal one was imported."
        case let .variantUnavailable(name, .gearSetChest):
            "\(name) has no chest bonus here; the set was imported without it."
        case let .variantUnavailable(name, .gearSetBackpack):
            "\(name) has no backpack bonus here; the set was imported without it."
        case let .switchedOff(name, slot):
            "\(name) was switched off: \(slot.limit)"
        case .targetOutOfCover(true):
            "The djtickle target was out of cover. Pick the target in the calculator."
        case .targetOutOfCover(false):
            "The djtickle target was in cover. Pick the target in the calculator."
        }
    }
}

extension ImportField {
    var title: LocalizedStringResource {
        switch self {
        case let .djtickle(field): field.title
        case let .unknownKey(key): "Unknown field \(key)"
        case .modifier: "Unknown modifier"
        case .gun: "Gun not in the gun list"
        }
    }
}

extension DjtickleField {
    var title: LocalizedStringResource {
        switch self {
        case .weaponClass: "Weapon class"
        case .standardGun, .namedGun, .exoticGun: "Gun"
        case .buildName: "Build name"
        case .weaponDamage: InputField.weaponDamage.title
        case .critChance: InputField.critChance.title
        case .critDamage: InputField.critDamage.title
        case .headshotDamage: InputField.headshotDamage.title
        case .damageToArmor: InputField.damageToArmor.title
        case .damageToHealth: InputField.damageToHealth.title
        case .reloadTime: InputField.reloadSeconds.title
        case .magazineSize: InputField.magazineSize.title
        case .rpm: InputField.rpm.title
        case .outOfCoverOption: "Out-of-cover option"
        case .gunOutOfCover, .gunOutOfCoverValue: "Gun out-of-cover attribute"
        case .extraOutOfCover: "Extra out-of-cover damage"
        case .targetOutOfCover: "Target is out of cover"
        case .gearSet: "Gear set"
        case .gearSetChest: "Gear set chest"
        case .gearSetBackpack: "Gear set backpack"
        case .chestTalent, .chestTalentPerfect: "Chest talent"
        case .backpackTalent, .backpackTalentPerfect: "Backpack talent"
        case .weaponTalent, .weaponTalentPerfect: "Weapon talent"
        case .secondWeaponTalent, .secondWeaponTalentPerfect: "Second weapon talent"
        case .exoticGear: "Exotic gear"
        case .coyoteRange: "Coyote's Mask range"
        case .echo: "Echo augment"
        case .paradox: "Paradox augment"
        case .overdrive: "Overdrive event"
        case .headshotRate: InputField.headshotRate.title
        case .accuracy: InputField.accuracy.title
        case .extraTotalWeaponDamage: InputField.totalWeaponDamage.title
        case .extraRateOfFire: "Extra rate of fire"
        case .extraCritChance: "Extra critical hit chance"
        case .extraCritDamage: "Extra critical hit damage"
        case .extraHeadshotDamage: "Extra headshot damage"
        case .extraDamageToArmor: "Extra damage to armor"
        case .extraMagazineSize: "Extra magazine size"
        case .extraReloadSpeed: "Extra reload speed"
        case .otherDamage: "Other damage bonus"
        }
    }
}

extension ImportCandidate {
    func title(from source: ImportSource) -> Text {
        if let name = build.name {
            return Text(verbatim: name)
        }
        switch source {
        case .shareLink:
            return Text("Shared build")
        case .djtickle:
            return Text("djtickle build \(id)")
        }
    }
}
