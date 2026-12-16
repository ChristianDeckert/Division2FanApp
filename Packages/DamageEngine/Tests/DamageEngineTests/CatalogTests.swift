import Foundation
import Testing
@testable import DamageEngine

@Suite("Bundled modifier catalog")
struct CatalogTests {
    let catalog: ModifierCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
    }

    @Test func idsAreUnique() {
        let ids = catalog.modifiers.map(\.id)
        #expect(Set(ids).count == ids.count)
        let sourceIDs = catalog.sources.map(\.id)
        #expect(Set(sourceIDs).count == sourceIDs.count)
    }

    @Test(arguments: try ModifierCatalog.bundled().modifiers)
    func entryIsWellFormed(_ modifier: ModifierDefinition) {
        #expect(!modifier.name.isEmpty)
        #expect(!modifier.summary.isEmpty)
        #expect(!modifier.variants.isEmpty)
        #expect(Set(modifier.variants.map(\.id)).count == modifier.variants.count)
        #expect(!modifier.sourceIDs.isEmpty)
        for sourceID in modifier.sourceIDs {
            #expect(catalog.source(id: sourceID) != nil, "unknown source \(sourceID) in \(modifier.id)")
        }
        if let defaultStacks = modifier.defaultStacks {
            #expect((1...modifier.defaultVariant.maxStacks).contains(defaultStacks))
        }
        for variant in modifier.variants {
            #expect(variant.maxStacks >= 1)
            #expect(!variant.effects.isEmpty)
            #expect(Set(variant.occupies).count == variant.occupies.count, "\(modifier.id)/\(variant.id) repeats a slot")
            if variant.isStacking {
                #expect(modifier.stackLabel != nil, "\(modifier.id) stacks but has no stack label")
            }
            for effect in variant.effects {
                #expect(effect.value > 0)
                if !effect.bucket.isPerHit {
                    #expect(effect.condition == .always, "\(modifier.id): \(effect.bucket) cannot be conditional")
                }
            }
        }
    }

    @Test(arguments: try ModifierCatalog.bundled().modifiers)
    func slotsFitTheKind(_ modifier: ModifierDefinition) {
        for variant in modifier.variants {
            let slots = Set(variant.occupies)
            let label = "\(modifier.id)/\(variant.id): \(variant.occupies)"
            switch modifier.kind {
            case .weaponTalent, .exoticWeapon:
                #expect(slots == [.weaponTalent], "\(label)")
            case .gearTalent:
                #expect(slots == [.chest] || slots == [.backpack], "\(label)")
            case .gearSet where modifier.id == "eclipse-protocol-backpack":
                #expect(slots == [.backpack], "\(label)")
            case .gearSet:
                let expected: [String: Set<GearSlot>] = [
                    "four": [.gearSet], "chest": [.gearSet, .chest],
                    "backpack": [.gearSet, .backpack], "both": [.gearSet, .chest, .backpack],
                ]
                #expect(expected[variant.id] == slots, "\(label)")
            case .exoticGear:
                #expect(slots.contains(.exoticArmor), "\(label)")
                #expect(slots.isSubset(of: [.exoticArmor, .chest, .backpack]), "\(label)")
            case .augment:
                #expect(slots.isEmpty, "\(label)")
            }
        }
    }

    @Test func slotValuesOutsideTheFiveSlotsAreRejected() {
        let variant = #"{"id":"normal","label":"Normal","effects":[{"bucket":"weaponDamage","value":1}],"maxStacks":1"#
        let gloves = variant + #","occupies":["gloves"]}"#
        let missing = variant + "}"
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(ModifierVariant.self, from: Data(gloves.utf8))
        }
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(ModifierVariant.self, from: Data(missing.utf8))
        }
    }

    @Test func combiningEntriesPointAtEachOtherAndShareTheirSlots() throws {
        let combining = catalog.modifiers.filter { $0.combinesWith != nil }
        #expect(combining.map(\.id).sorted() == ["memento-short-term", "memento-trophies"])
        for modifier in combining {
            for partnerID in modifier.combinesWith ?? [] {
                let partner = try #require(catalog.definition(id: partnerID), "unknown \(partnerID) in \(modifier.id)")
                #expect(partner.id != modifier.id)
                #expect(partner.combines(with: modifier), "\(partnerID) does not combine back with \(modifier.id)")
                #expect(Set(partner.variants.flatMap(\.occupies)) == Set(modifier.variants.flatMap(\.occupies)))
            }
        }
    }

    /// Chest or backpack as listed in div2hub/game-data gear_talents.csv (Perfect Companion only
    /// exists on the Henri chest).
    @Test func gearTalentSlotsFollowTheDataset() throws {
        let expected: [String: (normal: GearSlot, perfect: GearSlot?)] = [
            "glass-cannon": (.chest, .chest), "spotter": (.chest, .chest), "intimidate": (.chest, .chest),
            "focus": (.chest, .chest), "obliterate": (.chest, .chest), "spark": (.chest, .chest),
            "gunslinger": (.chest, .chest), "overwatch": (.chest, .chest),
            "opportunistic": (.backpack, .backpack), "vigilance": (.backpack, nil), "composure": (.backpack, .backpack),
            "companion": (.backpack, .chest), "concussion": (.backpack, .backpack), "wicked": (.backpack, nil),
        ]
        let gearTalents = catalog.modifiers.filter { $0.kind == .gearTalent }
        #expect(Set(gearTalents.map(\.id)) == Set(expected.keys))
        for talent in gearTalents {
            let slots = try #require(expected[talent.id])
            #expect(talent.variant(id: "normal")?.occupies == [slots.normal], "\(talent.id)")
            #expect(talent.variant(id: "perfect")?.occupies == slots.perfect.map { [$0] }, "\(talent.id)")
        }
    }

    @Test func resolveReportsUnknownSelections() {
        let selections = [
            ModifierSelection(modifierID: "glass-cannon", variantID: "perfect", stacks: 1),
            ModifierSelection(modifierID: "no-such-talent", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "glass-cannon", variantID: "no-such-variant", stacks: 1),
        ]
        let resolution = catalog.resolve(selections)
        #expect(resolution.active.map(\.definition.id) == ["glass-cannon"])
        #expect(resolution.unknown.count == 2)
    }

    /// The engine requires this: at a 50 % chance to refill 2 rounds the magazine never empties.
    @Test func refillSourcesTogetherStayBelowFiftyPercent() {
        let maximum = catalog.modifiers.map { modifier in
            modifier.variants.map { variant in
                variant.effects
                    .filter { $0.bucket == .magazineRefillChance }
                    .map { $0.scalesWithStacks ? $0.value * Double(variant.maxStacks) : $0.value }
                    .reduce(0, +)
            }
            .reduce(0, max)
        }
        .reduce(0, +)
        #expect(maximum > 0)
        #expect(maximum < 50)
    }

    @Test func paradoxAtSixPercentStretchesTheMagazine() throws {
        let paradox = try #require(catalog.definition(id: "paradox"))
        let stacks = paradox.initialStacks(for: paradox.defaultVariant)
        #expect(stacks == 12)
        let resolution = catalog.resolve([ModifierSelection(modifierID: "paradox", variantID: "normal", stacks: stacks)])
        let report = try DamageEngine.evaluate(.example, modifiers: resolution.active)
        // 6 % chance to refill 2 rounds: each shot uses 0.88 rounds
        #expect(abs(report.effectiveMagazineSize - 30 / 0.88) < 1e-9)
    }

    @Test func glassCannonPerfectIsThirtyPercent() throws {
        let resolution = catalog.resolve([ModifierSelection(modifierID: "glass-cannon", variantID: "perfect", stacks: 1)])
        let plain = try DamageEngine.evaluate(.example)
        let boosted = try DamageEngine.evaluate(.example, modifiers: resolution.active)
        let ratio = boosted[.mixed].sustainedDPS / plain[.mixed].sustainedDPS
        #expect(abs(ratio - 1.30) < 1e-9)
    }
}
