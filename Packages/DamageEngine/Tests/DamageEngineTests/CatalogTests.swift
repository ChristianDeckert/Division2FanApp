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
        if let ramp = modifier.ramp {
            #expect(ramp.amount > 0, "\(modifier.id) ramp gains nothing")
            #expect(modifier.variants.allSatisfy { $0.isStacking }, "\(modifier.id) ramps a variant without stacks")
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

    /// How stacks build up, from the talent text in div2hub/game-data (gear_talents.csv,
    /// weapon_talents.csv). Modifiers that stack on kills, skills, distance, cover, status effects
    /// or the magazine position have no ramp and apply at their selected stacks.
    @Test func rampsFollowTheTalentText() {
        let expected: [String: StackRamp] = [
            // "Weapon hits amplify total weapon damage by 0.65%, stacking up to 100 times."
            "strikers-gamble": StackRamp(per: .hit, amount: 1),
            // "Weapon hits on pulsed enemies add and refresh a stack" (target assumed pulsed)
            "heartbreaker": StackRamp(per: .hit, amount: 1),
            // "Shooting builds stacks to a max of 50."
            "tipping-scales": StackRamp(per: .shot, amount: 1),
            // "Critical hits increase total weapon damage by 1% for 10s. Stacks up to 20 times."
            "obliterate": StackRamp(per: .crit, amount: 1),
            // "Critical hits add a stack of 3% reload speed bonus."
            "fast-hands": StackRamp(per: .crit, amount: 1),
            // "Landing headshots adds a stack of bonus +10% weapon damage"
            "rifleman": StackRamp(per: .headshot, amount: 1),
            // "Gain 10% critical hit damage for every 0.5s you are firing."
            "strained": StackRamp(per: .firingSecond, amount: 2),
            // "Increases total weapon damage by 5% every second you are aiming"
            "focus": StackRamp(per: .second, amount: 1),
            // "While you have bonus armour, gain 3 stacks each second"
            "intimidate": StackRamp(per: .second, amount: 3),
            // "Reloading grants +1.2% weapon damage for 10s."
            "pumped-up": StackRamp(per: .reload, amount: 1),
            // "Hitting a shot with a Rifle or MMR grants a stack. ... Reloading will grant ... +4% Weapon
            // Damage per stack"
            "breaking-point": StackRamp(per: .reloadedHit, amount: 1),
            // "Weapon hits build stacks. Upon reaching 50 stacks, ... grant ... a stack of ... +65% Weapon Damage"
            "apex-protocol": StackRamp(per: .hit, amount: 1.0 / 50),
        ]
        let ramps = Dictionary(uniqueKeysWithValues: catalog.modifiers.compactMap { modifier in
            modifier.ramp.map { (modifier.id, $0) }
        })
        #expect(ramps == expected)
    }

    @Test func strikersGambleIsFullAfterOneHundredHits() throws {
        let resolution = catalog.resolve([ModifierSelection(modifierID: "strikers-gamble", variantID: "four", stacks: 100)])
        let report = try DamageEngine.evaluate(.example, modifiers: resolution.active)
        let timeline = try DamageEngine.timeline(.example, modifiers: resolution.active, target: .mixed)
        // Shot 100 is the 11th of the 4th magazine, after three magazines of 30 and three reloads.
        let expected = 3 * (report.timeToEmptySeconds + report.effectiveReloadSeconds) + 10 * 60 / report.effectiveRPM
        let full = try #require(timeline.stacksFullSeconds)
        #expect(abs(full - expected) < 1e-9)
        #expect(timeline.rampingModifiers.map(\.id) == ["strikers-gamble"])
    }

    @Test func breakingPointPaysOutOnTheFirstReload() throws {
        var input = DamageInput.example
        input.weaponClass = .rifle
        let resolution = catalog.resolve([ModifierSelection(modifierID: "breaking-point", variantID: "four", stacks: 20)])
        let report = try DamageEngine.evaluate(input, modifiers: resolution.active)
        let plain = try DamageEngine.timeline(input, target: .mixed)
        let timeline = try DamageEngine.timeline(input, modifiers: resolution.active, target: .mixed)
        // The first magazine's 30 hits grant all 20 stacks, but the bonus starts with the reload.
        #expect(abs(timeline.points[0].damage - plain.points[0].damage) < 1e-9)
        let full = try #require(timeline.stacksFullSeconds)
        #expect(abs(full - (report.timeToEmptySeconds + report.effectiveReloadSeconds)) < 1e-9)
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
