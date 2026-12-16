import Testing
@testable import DamageEngine

private func isClose(_ lhs: Double, _ rhs: Double, tolerance: Double = 1e-6) -> Bool {
    abs(lhs - rhs) <= tolerance * max(1, abs(rhs))
}

private let base = DamageInput(
    weaponClass: .assaultRifle,
    weaponDamage: 1000,
    rpm: 600,
    magazineSize: 30,
    reloadSeconds: 2,
    critChance: 50,
    critDamage: 50,
    headshotDamage: 100,
    damageToArmor: 10,
    damageToHealth: 20,
    damageToTargetOutOfCover: 10,
    headshotRate: 20,
    armorShare: 60,
    outOfCoverShare: 70
)

private func modifier(_ effects: [Effect], maxStacks: Int = 1, stacks: Int = 1, id: String = "test") -> ActiveModifier {
    let variant = ModifierVariant(id: "normal", label: "Normal", effects: effects, maxStacks: maxStacks)
    let definition = ModifierDefinition(
        id: id, name: id, kind: .gearTalent, summary: "", stackLabel: nil, defaultStacks: nil, variants: [variant],
        weaponClasses: nil, patch: "test", sourceIDs: [], confidence: .community, note: nil
    )
    return ActiveModifier(definition: definition, variant: variant, stacks: stacks)
}

@Suite("Per-hit formula")
struct PerHitTests {
    @Test func healthInCoverHitTypes() throws {
        let result = try DamageEngine.evaluate(base)[.healthInCover]
        // 1000 × (1 + DtH 0.2)
        #expect(isClose(result.body, 1200))
        // × (1 + CHD 0.5)
        #expect(isClose(result.critBody, 1800))
        // × (1 + HSD 1.0)
        #expect(isClose(result.head, 2400))
        // crit and headshot add: × (1 + 0.5 + 1.0)
        #expect(isClose(result.critHead, 3000))
    }

    @Test func armorUsesOnlyDamageToArmor() throws {
        let result = try DamageEngine.evaluate(base)[.armorInCover]
        #expect(isClose(result.body, 1100))
        #expect(isClose(result.critHead, 1000 * 2.5 * 1.1))
    }

    @Test func outOfCoverMultipliesSeparately() throws {
        let result = try DamageEngine.evaluate(base)[.healthOutOfCover]
        #expect(isClose(result.body, 1000 * 1.2 * 1.1))
    }

    @Test func averageWeightsCritAndHeadshotIndependently() throws {
        let result = try DamageEngine.evaluate(base)[.healthInCover]
        // 0.4·1200 + 0.4·1800 + 0.1·2400 + 0.1·3000 = 1200 × (1 + 0.5·0.5 + 0.2·1.0)
        #expect(isClose(result.averageHit, 1740))
    }
}

@Suite("Crit chance cap")
struct CritCapTests {
    @Test func capsAtSixtyPercent() throws {
        var input = base
        input.critChance = 70
        let report = try DamageEngine.evaluate(input)
        #expect(report.effectiveCritChance == 60)
        #expect(report.critChanceIsCapped)
    }

    @Test func redlineAddsTheEventBonusesAndRaisesTheCap() throws {
        var input = base
        input.critChance = 50
        let redline = ModelOptions(redlineOverdrive: true)
        let report = try DamageEngine.evaluate(input, options: redline)
        // 50 + 25 event bonus = 75, under the raised cap of 85
        #expect(report.effectiveCritChance == 75)
        #expect(report.critChanceCap == 85)
        // crit damage 50 + 50 event bonus
        #expect(isClose(report[.healthInCover].critBody, 1200 * 2.0))
        #expect(isClose(report.effectiveMagazineSize, 37.5))
        #expect(isClose(report.effectiveReloadSeconds, 1.6))
        input.critChance = 70
        #expect(try DamageEngine.evaluate(input, options: redline).effectiveCritChance == 85)
    }

    @Test func modifierCritChanceCountsTowardsCap() throws {
        let coyote = modifier([Effect(bucket: .critChance, value: 25)])
        let report = try DamageEngine.evaluate(base, modifiers: [coyote])
        #expect(report.uncappedCritChance == 75)
        #expect(report.effectiveCritChance == 60)
    }
}

@Suite("Damage per second")
struct DPSTests {
    @Test func burstAndSustained() throws {
        let result = try DamageEngine.evaluate(base)[.healthInCover]
        #expect(isClose(result.burstDPS, 1740 * 10))
        // 30 × 1740 / (30 × 0.1 s + 2 s reload)
        #expect(isClose(result.sustainedDPS, 10440))
    }

    @Test func rateOfFireMagazineAndReloadModifiers() throws {
        let mods = [
            modifier([Effect(bucket: .rateOfFire, value: 20)], id: "rof"),
            modifier([Effect(bucket: .magazineSize, value: 20)], id: "mag"),
            modifier([Effect(bucket: .reloadSpeed, value: 100)], id: "reload"),
        ]
        let report = try DamageEngine.evaluate(base, modifiers: mods)
        #expect(isClose(report.effectiveRPM, 720))
        #expect(isClose(report.effectiveMagazineSize, 36))
        #expect(isClose(report.effectiveReloadSeconds, 1))
        // 36 × 1740 / (36 × 60/720 + 1)
        #expect(isClose(report[.healthInCover].sustainedDPS, 36 * 1740 / 4))
    }

    @Test func mixedIsWeightedAverageOfFixedTargets() throws {
        let report = try DamageEngine.evaluate(base)
        let expected = 0.6 * 0.3 * report[.armorInCover].sustainedDPS
            + 0.6 * 0.7 * report[.armorOutOfCover].sustainedDPS
            + 0.4 * 0.3 * report[.healthInCover].sustainedDPS
            + 0.4 * 0.7 * report[.healthOutOfCover].sustainedDPS
        #expect(isClose(report[.mixed].sustainedDPS, expected))
    }
}

@Suite("Buckets")
struct BucketTests {
    @Test func amplifiersMultiplyWithEachOther() throws {
        let glassCannon = modifier([Effect(bucket: .amplified, value: 25)], id: "gc")
        let spotter = modifier([Effect(bucket: .amplified, value: 15)], id: "spotter")
        let plain = try DamageEngine.evaluate(base)
        let boosted = try DamageEngine.evaluate(base, modifiers: [glassCannon, spotter])
        for target in Target.allCases {
            #expect(isClose(boosted[target].sustainedDPS, plain[target].sustainedDPS * 1.25 * 1.15))
        }
    }

    @Test func totalWeaponDamageAddsWithinItsBucket() throws {
        let vigilance = modifier([Effect(bucket: .totalWeaponDamage, value: 25)], id: "vigilance")
        let composure = modifier([Effect(bucket: .totalWeaponDamage, value: 15)], id: "composure")
        let plain = try DamageEngine.evaluate(base)[.healthInCover]
        let boosted = try DamageEngine.evaluate(base, modifiers: [vigilance, composure])[.healthInCover]
        #expect(isClose(boosted.body, plain.body * 1.40))
    }

    @Test func totalWeaponDamageFoldedIntoWeaponDamagePool() throws {
        var input = base
        input.weaponDamageBonusOnCard = 100
        input.totalWeaponDamage = 40
        let folded = ModelOptions(totalWeaponDamageIsSeparateMultiplier: false)
        let result = try DamageEngine.evaluate(input, options: folded)[.healthInCover]
        // (100 + 100 + 40) / (100 + 100)
        #expect(isClose(result.body, 1200 * 1.2))
    }

    @Test func conditionalWeaponDamageRescalesTheCardPool() throws {
        var input = base
        input.weaponDamageBonusOnCard = 50
        let closeAndPersonal = modifier([Effect(bucket: .weaponDamage, value: 30)])
        let result = try DamageEngine.evaluate(input, modifiers: [closeAndPersonal])[.healthInCover]
        // (100 + 50 + 30) / (100 + 50)
        #expect(isClose(result.body, 1200 * 1.2))
    }

    @Test func headshotOnlyAmplifierLeavesBodyShotsAlone() throws {
        let mantis = modifier([Effect(bucket: .amplified, value: 65, condition: .headshotOnly)])
        let plain = try DamageEngine.evaluate(base)[.healthInCover]
        let boosted = try DamageEngine.evaluate(base, modifiers: [mantis])[.healthInCover]
        #expect(isClose(boosted.body, plain.body))
        #expect(isClose(boosted.critBody, plain.critBody))
        #expect(isClose(boosted.head, plain.head * 1.65))
        #expect(isClose(boosted.critHead, plain.critHead * 1.65))
    }

    @Test func vsHealthConditionSkipsArmor() throws {
        let naked = modifier([Effect(bucket: .headshotDamage, value: 50, condition: .vsHealth)])
        let report = try DamageEngine.evaluate(base, modifiers: [naked])
        #expect(isClose(report[.armorInCover].head, 1000 * 2.0 * 1.1))
        #expect(isClose(report[.healthInCover].head, 1000 * 2.5 * 1.2))
    }

    @Test func stacksScaleLinearlyAndNonScalingEffectsStayFixed() throws {
        let huntersFury = modifier(
            [Effect(bucket: .amplified, value: 35, scalesWithStacks: false), Effect(bucket: .amplified, value: 5)],
            maxStacks: 5, stacks: 4
        )
        let plain = try DamageEngine.evaluate(base)[.healthInCover]
        let boosted = try DamageEngine.evaluate(base, modifiers: [huntersFury])[.healthInCover]
        #expect(isClose(boosted.body, plain.body * 1.35 * 1.20))
    }

    @Test func stacksAreClampedToTheVariantRange() {
        #expect(modifier([Effect(bucket: .amplified, value: 1)], maxStacks: 100, stacks: 500).stacks == 100)
        #expect(modifier([Effect(bucket: .amplified, value: 1)], maxStacks: 100, stacks: -3).stacks == 0)
        #expect(modifier([Effect(bucket: .amplified, value: 1)], maxStacks: 1, stacks: 0).stacks == 1)
    }
}

@Suite("Breakdown and validation")
struct BreakdownAndValidationTests {
    @Test func breakdownStepsMultiplyToTheAverageHit() throws {
        let mods = [
            modifier([Effect(bucket: .amplified, value: 25)], id: "gc"),
            modifier([Effect(bucket: .amplified, value: 65, condition: .headshotOnly)], id: "mantis"),
            modifier([Effect(bucket: .totalWeaponDamage, value: 25)], id: "vigilance"),
        ]
        let report = try DamageEngine.evaluate(base, modifiers: mods)
        for target in Target.allCases {
            let product = report.breakdown(for: target).map(\.value).reduce(1, *)
            #expect(isClose(product, report[target].averageHit))
        }
    }

    @Test func invalidInputThrowsWithEveryIssue() {
        var input = base
        input.weaponDamage = 0
        input.headshotRate = 120
        #expect(throws: InvalidInputError(issues: [
            InputIssue(field: .weaponDamage, problem: .mustBePositive),
            InputIssue(field: .headshotRate, problem: .outOfRange(0...100)),
        ])) {
            try DamageEngine.evaluate(input)
        }
    }
}

@Suite("Reference example")
struct ReferenceExampleTests {
    /// The old app's example build (without the removed "damage to elites"). Values are checked
    /// by hand in Docs/DamageModel.md.
    @Test func oldExampleBuild() throws {
        let report = try DamageEngine.evaluate(DamageInput.example)
        let health = report[.healthInCover]
        #expect(isClose(health.body, 5250))
        #expect(isClose(health.critBody, 9450))
        #expect(isClose(health.head, 11025))
        #expect(isClose(health.critHead, 15225))
        #expect(isClose(health.averageHit, 6510))
        #expect(isClose(health.burstDPS, 70525))
        #expect(isClose(health.sustainedDPS, 39540.6, tolerance: 1e-5))
    }
}
