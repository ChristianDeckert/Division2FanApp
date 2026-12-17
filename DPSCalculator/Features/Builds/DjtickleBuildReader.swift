import DamageEngine
import Foundation

/// Maps one djtickle build object onto a `Build`. Each field is read once; what is left over at
/// the end is unknown and noted.
nonisolated struct DjtickleBuildReader {
    private static let weaponClasses: [String: WeaponClass] = [
        "ar": .assaultRifle, "smg": .submachineGun, "lmg": .lightMachineGun, "rifle": .rifle,
        "mmr": .marksmanRifle, "shotgun": .shotgun, "pistol": .pistol,
    ]

    private static let stats: [(field: DjtickleField, input: InputField)] = [
        (.weaponDamage, .weaponDamage), (.rpm, .rpm), (.magazineSize, .magazineSize), (.reloadTime, .reloadSeconds),
        (.critChance, .critChance), (.critDamage, .critDamage), (.headshotDamage, .headshotDamage),
        (.damageToArmor, .damageToArmor), (.damageToHealth, .damageToHealth),
    ]

    /// djtickle's extra fields that join the same additive pool as the stat page value they are
    /// added to, so the sum computes the same as djtickle's separate fields.
    private static let extras: [(field: DjtickleField, input: InputField)] = [
        (.extraCritChance, .critChance), (.extraCritDamage, .critDamage), (.extraHeadshotDamage, .headshotDamage),
        (.extraDamageToArmor, .damageToArmor), (.extraTotalWeaponDamage, .totalWeaponDamage),
        (.extraOutOfCover, .damageToTargetOutOfCover),
    ]

    /// Fields without an input or modifier here.
    private static let unsupported: [DjtickleField] = [
        .outOfCoverOption, .extraRateOfFire, .extraMagazineSize, .extraReloadSpeed, .otherDamage,
    ]

    let catalog: ModifierCatalog
    let weapons: WeaponCatalog
    private var fields: [String: JSONValue]
    private(set) var notes: [ImportNote] = []

    init(fields: [String: JSONValue], catalog: ModifierCatalog, weapons: WeaponCatalog) {
        self.fields = fields
        self.catalog = catalog
        self.weapons = weapons
    }

    mutating func build(scenario: DjtickleScenario) -> Build {
        let name = Build.normalizedName(text(.buildName))
        let weaponClass = readWeaponClass()
        let gun = readGun(of: weaponClass)
        var input = readStats(weaponClass: weaponClass, gun: gun)
        readScenario(into: &input, page: scenario)
        let options = ModelOptions(overdrive: readOverdrive())
        let selections = readModifiers(gun: gun)
        noteRemainingFields()

        let imported = Build(name: name, input: input, selections: selections, options: options)
        let (build, cleanup) = imported.cleaned(catalog: catalog, weapons: weapons)
        notes += cleanup.notes
        return build
    }

    // MARK: - Reading fields

    private func isPresent(_ field: DjtickleField) -> Bool {
        fields[field.rawValue].map { !$0.isBlank } ?? false
    }

    /// Removes `field` and returns its value; a blank value counts as absent.
    private mutating func take(_ field: DjtickleField) -> JSONValue? {
        guard let value = fields.removeValue(forKey: field.rawValue), !value.isBlank else { return nil }
        return value
    }

    private mutating func noteNotImported(_ field: DjtickleField, _ value: String) {
        notes.append(.notImported(.djtickle(field), value: value))
    }

    private mutating func number(_ field: DjtickleField) -> Double? {
        guard let value = take(field) else { return nil }
        guard let number = value.number else {
            noteNotImported(field, value.displayText)
            return nil
        }
        return number
    }

    private mutating func flag(_ field: DjtickleField) -> Bool {
        guard let value = take(field) else { return false }
        guard let flag = value.flag else {
            noteNotImported(field, value.displayText)
            return false
        }
        return flag
    }

    private mutating func text(_ field: DjtickleField) -> String? {
        guard let value = take(field) else { return nil }
        guard case let .string(text) = value else {
            noteNotImported(field, value.displayText)
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Weapon and stats

    private mutating func readWeaponClass() -> WeaponClass {
        let code = text(.weaponClass)
        if let code, let weaponClass = Self.weaponClasses[code.lowercased()] {
            return weaponClass
        }
        if let code {
            noteNotImported(.weaponClass, code)
        }
        notes.append(.missingWeaponClass)
        return .assaultRifle
    }

    /// djtickle keeps separate picks for exotic, named and regular guns. The first one set in
    /// that order is the gun; any other is noted.
    private mutating func readGun(of weaponClass: WeaponClass) -> Weapon? {
        let picks: [(field: DjtickleField, name: String)] = [DjtickleField.exoticGun, .namedGun, .standardGun]
            .compactMap { field in text(field).map { (field, $0) } }
        guard let pick = picks.first else { return nil }
        for unused in picks.dropFirst() {
            noteNotImported(unused.field, unused.name)
        }
        let key = NameKey(pick.name)
        if let gun = weapons.weapons(of: weaponClass).first(where: { NameKey($0.name) == key }) {
            return gun
        }
        noteNotImported(pick.field, pick.name)
        return nil
    }

    private mutating func readStats(weaponClass: WeaponClass, gun: Weapon?) -> DamageInput {
        let profile = weaponClass.profile
        var input = DamageInput(
            weaponClass: weaponClass, weaponName: gun?.name, weaponDamage: 0,
            rpm: gun?.rpm ?? profile.rpm, magazineSize: gun?.magazineSize ?? profile.magazineSize,
            reloadSeconds: gun?.reloadSeconds ?? profile.reloadSeconds
        )
        for stat in Self.stats {
            let wasPresent = isPresent(stat.field)
            if let value = number(stat.field) {
                input[stat.input] = value
            } else if !wasPresent {
                notes.append(.missingStat(stat.input, value: input[stat.input]))
            }
        }
        for extra in Self.extras {
            if let value = number(extra.field) {
                input[extra.input] += value
            }
        }
        let gunHasOutOfCover = flag(.gunOutOfCover)
        let gunOutOfCover = number(.gunOutOfCoverValue)
        if gunHasOutOfCover {
            if let gunOutOfCover {
                input.damageToTargetOutOfCover += gunOutOfCover
            } else {
                noteNotImported(.gunOutOfCover, String(true))
            }
        }
        return input
    }

    private mutating func readScenario(into input: inout DamageInput, page: DjtickleScenario) {
        let ownRate = take(.headshotRate)
        if let rate = DjtickleImport.percent(ownRate, field: .headshotRate, notes: &notes) ?? page.headshotRate {
            input.headshotRate = rate
        } else {
            notes.append(.missingStat(.headshotRate, value: input.headshotRate))
        }
        let ownAccuracy = take(.accuracy)
        if let accuracy = DjtickleImport.percent(ownAccuracy, field: .accuracy, notes: &notes) ?? page.accuracy {
            input.accuracy = accuracy
        } else {
            notes.append(.missingStat(.accuracy, value: input.accuracy))
        }
    }

    private mutating func readOverdrive() -> OverdriveEvent {
        guard let name = text(.overdrive) else { return .none }
        if let event = OverdriveEvent(rawValue: name.lowercased()) {
            return event
        }
        noteNotImported(.overdrive, name)
        return .none
    }

    private mutating func noteRemainingFields() {
        for field in Self.unsupported {
            if let value = take(field), !value.isOff {
                noteNotImported(field, value.displayText)
            }
        }
        if let value = take(.targetOutOfCover) {
            if let isOutOfCover = value.flag {
                notes.append(.targetOutOfCover(isOutOfCover))
            } else {
                noteNotImported(.targetOutOfCover, value.displayText)
            }
        }
        for key in fields.keys.sorted() {
            if let value = fields[key], !value.isBlank {
                notes.append(.notImported(.unknownKey(key), value: value.displayText))
            }
        }
        fields.removeAll()
    }
}

// MARK: - Modifiers

nonisolated extension DjtickleBuildReader {
    private static let coyoteRanges: [String: String] = [
        "0-15": "coyotes-mask-close", "close": "coyotes-mask-close", "near": "coyotes-mask-close",
        "15-25": "coyotes-mask-mid", "mid": "coyotes-mask-mid", "medium": "coyotes-mask-mid",
        "25+": "coyotes-mask-far", "25": "coyotes-mask-far", "far": "coyotes-mask-far", "long": "coyotes-mask-far",
    ]

    private static let mementoIDs = ["memento-trophies", "memento-short-term"]

    /// In the order that keeps a modifier when a later one wants the same gear slot: the exotic
    /// gun's talent before a weapon talent, a gear set's chest or backpack before the talent there.
    fileprivate mutating func readModifiers(gun: Weapon?) -> [ModifierSelection] {
        var selections: [ModifierSelection] = []
        if let gun, gun.rarity == .exotic {
            if let talent = modifier(named: gun.name, kind: .exoticWeapon) {
                selections.append(Self.selection(talent))
            } else {
                notes.append(.exoticTalentUnavailable(gunName: gun.name))
            }
        }
        selections += talent(.weaponTalent, perfect: .weaponTalentPerfect, kind: .weaponTalent)
        selections += talent(.secondWeaponTalent, perfect: .secondWeaponTalentPerfect, kind: .weaponTalent)
        selections += gearSet()
        selections += exoticGear()
        selections += talent(.chestTalent, perfect: .chestTalentPerfect, kind: .gearTalent)
        selections += talent(.backpackTalent, perfect: .backpackTalentPerfect, kind: .gearTalent)
        selections += augment(.echo, id: "echo")
        selections += augment(.paradox, id: "paradox")
        return selections
    }

    private func modifier(named name: String, kind: ModifierDefinition.Kind) -> ModifierDefinition? {
        let key = NameKey(name)
        return catalog.modifiers.first { $0.kind == kind && NameKey($0.name) == key }
    }

    private static func selection(_ definition: ModifierDefinition, _ variant: ModifierVariant? = nil) -> ModifierSelection {
        let variant = variant ?? definition.defaultVariant
        return ModifierSelection(modifierID: definition.id, variantID: variant.id,
                                 stacks: definition.initialStacks(for: variant))
    }

    private mutating func talent(
        _ field: DjtickleField, perfect perfectField: DjtickleField, kind: ModifierDefinition.Kind
    ) -> [ModifierSelection] {
        var wantsPerfect = flag(perfectField)
        guard var name = text(field) else { return [] }
        if name.lowercased().hasPrefix("perfect ") {
            name = String(name.dropFirst("perfect ".count))
            wantsPerfect = true
        }
        guard let definition = modifier(named: name, kind: kind) else {
            noteNotImported(field, name)
            return []
        }
        guard wantsPerfect else { return [Self.selection(definition)] }
        guard let perfect = definition.variant(id: "perfect") else {
            notes.append(.variantUnavailable(modifierName: definition.name, .perfect))
            return [Self.selection(definition)]
        }
        return [Self.selection(definition, perfect)]
    }

    private mutating func gearSet() -> [ModifierSelection] {
        let wantsChest = flag(.gearSetChest)
        let wantsBackpack = flag(.gearSetBackpack)
        guard let text = text(.gearSet) else { return [] }
        // "Striker's Battlegear (4 pieces)". Only the 4-piece bonuses are modeled.
        let match = text.firstMatch(of: /^(.+?)\s*\((\d+)\s*pieces?\)$/.ignoresCase())
        let pieces = match.flatMap { Int($0.2) } ?? 4
        guard pieces >= 4, let definition = modifier(named: match.map { String($0.1) } ?? text, kind: .gearSet) else {
            noteNotImported(.gearSet, text)
            return []
        }
        let useChest = wantsChest && definition.variants.contains { $0.occupies.contains(.chest) }
        let useBackpack = wantsBackpack && definition.variants.contains { $0.occupies.contains(.backpack) }
        let variant = definition.variants.first {
            $0.occupies.contains(.chest) == useChest && $0.occupies.contains(.backpack) == useBackpack
        }
        if wantsChest, !useChest || variant == nil {
            notes.append(.variantUnavailable(modifierName: definition.name, .gearSetChest))
        }
        if wantsBackpack, !useBackpack || variant == nil {
            notes.append(.variantUnavailable(modifierName: definition.name, .gearSetBackpack))
        }
        return [Self.selection(definition, variant)]
    }

    private mutating func exoticGear() -> [ModifierSelection] {
        let range = take(.coyoteRange)
        guard let name = text(.exoticGear) else { return [] }
        let ids: [String]
        switch NameKey(name) {
        case NameKey("Coyote's Mask"):
            guard case let .string(rangeText)? = range, let id = Self.coyoteRanges[Self.rangeKey(rangeText)] else {
                noteNotImported(.coyoteRange, range?.displayText ?? "")
                noteNotImported(.exoticGear, name)
                return []
            }
            ids = [id]
        case NameKey("Memento"):
            ids = Self.mementoIDs
        default:
            guard let definition = modifier(named: name, kind: .exoticGear) else {
                noteNotImported(.exoticGear, name)
                return []
            }
            return [Self.selection(definition)]
        }
        let definitions = ids.compactMap(catalog.definition(id:))
        guard definitions.count == ids.count else {
            noteNotImported(.exoticGear, name)
            return []
        }
        return definitions.map { Self.selection($0) }
    }

    /// "0–15 m" → "0-15", "25 m+" → "25+".
    private static func rangeKey(_ text: String) -> String {
        let compact = text.lowercased()
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .filter { !$0.isWhitespace }
        return compact.contains(where: \.isNumber) ? compact.replacingOccurrences(of: "m", with: "") : compact
    }

    /// On/off, or the proc chance in percent. The catalog models Echo and Paradox in stacks of
    /// one chance step each, so the chance converts to stacks.
    private mutating func augment(_ field: DjtickleField, id: String) -> [ModifierSelection] {
        guard let value = take(field), !value.isOff else { return [] }
        guard let definition = catalog.definition(id: id) else {
            noteNotImported(field, value.displayText)
            return []
        }
        if value.flag == true {
            return [Self.selection(definition)]
        }
        let variant = definition.defaultVariant
        guard let chance = value.number, let step = variant.effects.first?.value, step > 0,
              case let stacks = Int((chance / step).rounded()), (1...variant.maxStacks).contains(stacks)
        else {
            noteNotImported(field, value.displayText)
            return []
        }
        return [ModifierSelection(modifierID: definition.id, variantID: variant.id, stacks: stacks)]
    }
}
