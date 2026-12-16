import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("One modifier per gear slot in the store")
struct GearSlotRuleTests {
    typealias SlotReplacement = CalculatorStore.SlotReplacement

    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
        weapons = try WeaponCatalog.bundled()
    }

    private func makeStore() -> CalculatorStore {
        CalculatorStore(catalog: catalog, weapons: weapons, stateStore: InMemoryCalculatorStateStore())
    }

    private func modifier(_ id: String) throws -> ModifierDefinition {
        try #require(catalog.definition(id: id))
    }

    @Test func secondBackpackTalentSwitchesTheFirstOff() throws {
        let store = makeStore()
        store.setActive(true, modifier: try modifier("vigilance"))
        store.setActive(true, modifier: try modifier("glass-cannon"))
        #expect(store.slotReplacements.isEmpty)
        store.setActive(true, modifier: try modifier("composure"))
        #expect(store.selections.map(\.modifierID) == ["glass-cannon", "composure"])
        #expect(store.slotReplacements == [SlotReplacement(modifierName: "Vigilance", slot: .backpack)])
    }

    @Test func exoticWeaponReplacesTheWeaponTalent() throws {
        let store = makeStore()
        store.setActive(true, modifier: try modifier("optimist"))
        store.setActive(true, modifier: try modifier("strega"))
        #expect(store.selections.map(\.modifierID) == ["strega"])
        #expect(store.slotReplacements == [SlotReplacement(modifierName: "Optimist", slot: .weaponTalent)])
    }

    @Test func upgradingAGearSetVariantSwitchesOffChestAndBackpackTalents() throws {
        let store = makeStore()
        let striker = try modifier("strikers-gamble")
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.setActive(true, modifier: try modifier("vigilance"))
        store.setActive(true, modifier: striker)
        #expect(store.slotReplacements.isEmpty)
        store.setVariant("both", for: striker)
        #expect(store.selections.map(\.modifierID) == ["strikers-gamble"])
        #expect(store.selection(for: striker)?.variantID == "both")
        #expect(store.slotReplacements == [
            SlotReplacement(modifierName: "Glass Cannon", slot: .chest),
            SlotReplacement(modifierName: "Vigilance", slot: .backpack),
        ])
    }

    @Test func perfectCompanionMovesToTheChest() throws {
        let store = makeStore()
        let companion = try modifier("companion")
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.setActive(true, modifier: companion)
        #expect(store.selections.count == 2)
        store.setVariant("perfect", for: companion)
        #expect(store.selections.map(\.modifierID) == ["companion"])
        #expect(store.slotReplacements == [SlotReplacement(modifierName: "Glass Cannon", slot: .chest)])
    }

    @Test func bothPartsOfMementoStayOn() throws {
        let store = makeStore()
        store.setActive(true, modifier: try modifier("memento-trophies"))
        store.setActive(true, modifier: try modifier("memento-short-term"))
        #expect(store.selections.count == 2)
        #expect(store.slotReplacements.isEmpty)
        store.setActive(true, modifier: try modifier("sarru"))
        #expect(store.selections.map(\.modifierID) == ["sarru"])
        #expect(store.slotReplacements.map(\.slot) == [.exoticArmor, .exoticArmor])
    }

    @Test func noticeLastsUntilTheNextSwitchOrDismissal() throws {
        let store = makeStore()
        store.setActive(true, modifier: try modifier("vigilance"))
        store.setActive(true, modifier: try modifier("composure"))
        #expect(!store.slotReplacements.isEmpty)
        store.setStacks(1, for: try modifier("composure"))
        #expect(!store.slotReplacements.isEmpty)
        store.dismissSlotReplacements()
        #expect(store.slotReplacements.isEmpty)

        store.setActive(true, modifier: try modifier("vigilance"))
        #expect(!store.slotReplacements.isEmpty)
        store.setActive(true, modifier: try modifier("glass-cannon"))
        #expect(store.slotReplacements.isEmpty)

        store.setActive(true, modifier: try modifier("spotter"))
        store.clearModifiers()
        #expect(store.slotReplacements.isEmpty)
    }

    /// Composure (+15 % total weapon damage) replacing Vigilance (+25 %): 1.15 / 1.25 − 1 = −8 %.
    @Test func dpsGainCountsWhatGetsReplaced() throws {
        let store = makeStore()
        let composure = try modifier("composure")
        store.setActive(true, modifier: try modifier("vigilance"))
        #expect(store.modifiersReplaced(byActivating: composure).map(\.id) == ["vigilance"])
        #expect(abs(try #require(store.dpsGain(of: composure)) - (1.15 / 1.25 - 1)) < 1e-9)
        #expect(store.modifiersReplaced(byActivating: try modifier("glass-cannon")).isEmpty)
    }

    @Test func savedBuild12StateWithTwoTalentsPerSlotKeepsTheFirst() throws {
        let suite = "GearSlotRuleTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = """
        {"version":1,"input":{"weaponClass":"assaultRifle","weaponDamage":5000,"rpm":650,"magazineSize":30,
        "reloadSeconds":2.17,"critChance":30,"critDamage":80,"headshotDamage":110,"damageToArmor":8,
        "damageToHealth":5,"damageToTargetOutOfCover":10,"weaponDamageBonusOnCard":0,"totalWeaponDamage":0,
        "amplifiedDamage":0,"headshotRate":0,"armorShare":60,"outOfCoverShare":70},
        "selections":[{"modifierID":"vigilance","variantID":"normal","stacks":1},
        {"modifierID":"composure","variantID":"normal","stacks":1},
        {"modifierID":"removed-talent","variantID":"normal","stacks":1},
        {"modifierID":"glass-cannon","variantID":"normal","stacks":1},
        {"modifierID":"spotter","variantID":"perfect","stacks":1},
        {"modifierID":"optimist","variantID":"normal","stacks":5}],
        "options":{"redlineOverdrive":false,"totalWeaponDamageIsSeparateMultiplier":true},
        "selectedTarget":"mixed"}
        """
        defaults.set(Data(saved.utf8), forKey: UserDefaultsCalculatorStateStore.legacyKey)

        let store = CalculatorStore(catalog: catalog, weapons: weapons,
                                    stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.selections.map(\.modifierID) == ["vigilance", "glass-cannon", "optimist"])
        #expect(store.input.weaponName == nil)
        #expect(store.restoreNotice == CalculatorStore.RestoreNotice(
            droppedModifierCount: 1, switchedOffModifiers: ["Composure", "Spotter"]
        ))

        let relaunched = CalculatorStore(catalog: catalog, weapons: weapons,
                                         stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(relaunched.restoreNotice == nil, "the cleaned-up state was saved")
        #expect(relaunched.selections.map(\.modifierID) == ["vigilance", "glass-cannon", "optimist"])
    }
}
