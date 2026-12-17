import Testing
@testable import DamageEngine

@Suite("One modifier per gear slot")
struct GearSlotTests {
    let catalog: ModifierCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
    }

    private func select(_ modifierID: String, _ variantID: String = "normal") -> ModifierSelection {
        ModifierSelection(modifierID: modifierID, variantID: variantID, stacks: 1)
    }

    private func conflicts(
        of modifierID: String, _ variantID: String = "normal", with selections: [ModifierSelection]
    ) throws -> [String: GearSlot] {
        let modifier = try #require(catalog.definition(id: modifierID))
        let variant = try #require(modifier.variant(id: variantID))
        let conflicts = catalog.slotConflicts(of: modifier, variant: variant, with: selections)
        return Dictionary(uniqueKeysWithValues: conflicts.map { ($0.definition.id, $0.slot) })
    }

    @Test func twoBackpackTalentsClash() throws {
        #expect(try conflicts(of: "composure", with: [select("vigilance")]) == ["vigilance": .backpack])
        #expect(try conflicts(of: "spotter", with: [select("glass-cannon")]) == ["glass-cannon": .chest])
        #expect(try conflicts(of: "glass-cannon", with: [select("vigilance")]).isEmpty)
    }

    @Test func exoticWeaponTakesTheWeaponTalent() throws {
        #expect(try conflicts(of: "strega", with: [select("optimist"), select("glass-cannon")]) == ["optimist": .weaponTalent])
    }

    @Test func gearSetUpgradesAlsoTakeChestAndBackpack() throws {
        let worn = [select("glass-cannon"), select("vigilance"), select("heartbreaker", "four")]
        #expect(try conflicts(of: "strikers-gamble", "four", with: worn) == ["heartbreaker": .gearSet])
        #expect(try conflicts(of: "strikers-gamble", "chest", with: worn) == ["glass-cannon": .chest, "heartbreaker": .gearSet])
        #expect(try conflicts(of: "strikers-gamble", "both", with: worn)
            == ["glass-cannon": .chest, "vigilance": .backpack, "heartbreaker": .gearSet])
    }

    @Test func aSharedGearSetIsNamedBeforeASharedChest() throws {
        #expect(try conflicts(of: "tipping-scales", "chest", with: [select("strikers-gamble", "both")])
            == ["strikers-gamble": .gearSet])
    }

    @Test func eclipseBackpackOnlyTakesTheBackpack() throws {
        #expect(try conflicts(of: "eclipse-protocol-backpack", "backpack",
                              with: [select("strikers-gamble", "chest"), select("composure")]) == ["composure": .backpack])
        #expect(try conflicts(of: "eclipse-protocol-backpack", "backpack", with: [select("strikers-gamble", "backpack")])
            == ["strikers-gamble": .backpack])
    }

    @Test func exoticArmorIsLimitedToOnePiece() throws {
        #expect(try conflicts(of: "sarru", with: [select("memento-trophies")]) == ["memento-trophies": .exoticArmor])
        #expect(try conflicts(of: "catalyst", with: [select("coyotes-mask-far")]) == ["coyotes-mask-far": .exoticArmor])
        #expect(try conflicts(of: "coyotes-mask-close", with: [select("coyotes-mask-mid")]) == ["coyotes-mask-mid": .exoticArmor])
        #expect(try conflicts(of: "memento-trophies", with: [select("vigilance")]) == ["vigilance": .backpack])
        #expect(try conflicts(of: "catalyst", with: [select("vigilance"), select("glass-cannon")]).isEmpty)
    }

    @Test func bothPartsOfMementoStayTogether() throws {
        #expect(try conflicts(of: "memento-short-term", with: [select("memento-trophies")]).isEmpty)
        #expect(try conflicts(of: "memento-trophies", with: [select("memento-short-term")]).isEmpty)
    }

    @Test func augmentsTakeNoSlot() throws {
        let everything = catalog.modifiers.map { select($0.id, $0.defaultVariant.id) }
        #expect(try conflicts(of: "echo", with: everything).isEmpty)
        #expect(try conflicts(of: "paradox", with: everything).isEmpty)
    }

    @Test func perfectCompanionMovesToTheChest() throws {
        let worn = [select("glass-cannon"), select("vigilance")]
        #expect(try conflicts(of: "companion", "normal", with: worn) == ["vigilance": .backpack])
        #expect(try conflicts(of: "companion", "perfect", with: worn) == ["glass-cannon": .chest])
    }

    @Test func aModifierNeverClashesWithItself() throws {
        #expect(try conflicts(of: "strikers-gamble", "both", with: [select("strikers-gamble", "four")]).isEmpty)
    }

    @Test func unknownSelectionsAreLeftToResolve() throws {
        #expect(try conflicts(of: "vigilance", with: [select("removed-talent"), select("composure", "no-such-variant")]).isEmpty)
    }

    @Test func removingConflictsKeepsTheFirstInEachSlot() {
        let saved = [
            select("vigilance"), select("composure"), select("removed-talent"), select("glass-cannon"),
            select("memento-trophies"), select("memento-short-term"), select("spotter", "perfect"), select("echo"),
        ]
        let result = catalog.removingSlotConflicts(from: saved)
        #expect(result.kept.map(\.modifierID) == ["vigilance", "removed-talent", "glass-cannon", "echo"])
        #expect(result.dropped.map(\.definition.id) == ["composure", "memento-trophies", "memento-short-term", "spotter"])
        #expect(result.dropped.map(\.slot) == [.backpack, .backpack, .backpack, .chest])
        #expect(result.dropped.map(\.selection) == [saved[1], saved[4], saved[5], saved[6]])
    }
}
