import Foundation
import Testing
@testable import DamageEngine

/// The cross-check scenarios from Docs/Validation.md with the values djtickle's calculator v473
/// (Red Horizon) reported for the same builds on 2026-12-16 (S1–S10) and 2026-12-17 (overdrive
/// events). A `nil` reference asserts nothing.
struct ValidationScenario: Sendable, CustomTestStringConvertible {
    struct Reference: Sendable {
        var hitVsArmor: Double?
        var hitVsHealth: Double?
        var burstDPS: Double?
        var sustainedDPS: Double?
    }

    let id: String
    let input: DamageInput
    let modifiers: [ModifierSelection]
    let options: ModelOptions
    let target: Target
    let djtickle: Reference

    var testDescription: String { id }

    static let baseAR = DamageInput(
        weaponClass: .assaultRifle, weaponDamage: 80000, rpm: 650, magazineSize: 30, reloadSeconds: 1.91,
        critChance: 30, critDamage: 80, headshotDamage: 110, damageToArmor: 6, damageToHealth: 21,
        damageToTargetOutOfCover: 10, headshotRate: 0
    )

    static let shotgun = DamageInput(
        weaponClass: .shotgun, weaponDamage: 150_000, rpm: 160, magazineSize: 7, reloadSeconds: 3.34,
        critChance: 15, critDamage: 50, headshotDamage: 45, damageToArmor: 18, headshotRate: 0
    )

    /// djtickle takes the weapon damage pool from the entered damage and the picked gun's base
    /// damage (ACR 58,897, AK-M 67,175), so Deadeye's weapon damage needs the same card bonus here.
    static let acrCardBonus = (80000.0 / 58897 - 1) * 100
    static let akmCardBonus = (80000.0 / 67175 - 1) * 100

    static func with(_ base: DamageInput, _ change: (inout DamageInput) -> Void) -> DamageInput {
        var copy = base
        change(&copy)
        return copy
    }

    static let none = Reference()

    /// Body hit vs armor, body hit vs health, burst DPS, sustained DPS as djtickle shows them.
    static func ref(_ armor: Double, _ health: Double, _ burst: Double, _ sustained: Double) -> Reference {
        Reference(hitVsArmor: armor, hitVsHealth: health, burstDPS: burst, sustainedDPS: sustained)
    }

    static let all: [ValidationScenario] = [
        ValidationScenario(id: "S1 plain AR", input: baseAR, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: ref(84800, 96800, 1_300_000, 769_562)),
        ValidationScenario(id: "S2 crit chance 70 % capped",
                           input: with(baseAR) { $0.critChance = 70 }, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: ref(84800, 96800, 1_550_000, 918_510)),
        ValidationScenario(id: "S3 Redline overdrive",
                           input: with(baseAR) { $0.critChance = 70 }, modifiers: [],
                           options: ModelOptions(overdrive: .redline), target: .healthInCover,
                           djtickle: ref(84800, 96800, 2_210_000, 1_530_000)),
        ValidationScenario(id: "S4 MMR 100 % headshots",
                           input: DamageInput(weaponClass: .marksmanRifle, weaponDamage: 400_000, rpm: 60,
                                              magazineSize: 7, reloadSeconds: 3.98, critChance: 20, critDamage: 60,
                                              headshotDamage: 171, damageToArmor: 6, damageToHealth: 0,
                                              headshotRate: 100),
                           modifiers: [], options: ModelOptions(), target: .armorInCover,
                           djtickle: ref(424_000, 400_000, 1_200_000, 764_976)),
        ValidationScenario(id: "S5 shotgun vs armor",
                           input: shotgun, modifiers: [], options: ModelOptions(), target: .armorInCover,
                           djtickle: ref(177_000, 150_000, 507_400, 223_290)),
        ValidationScenario(id: "S6 LMG out of cover",
                           input: DamageInput(weaponClass: .lightMachineGun, weaponDamage: 70000, rpm: 700,
                                              magazineSize: 100, reloadSeconds: 3.85, critChance: 25,
                                              critDamage: 60, headshotDamage: 65, damageToArmor: 6,
                                              damageToTargetOutOfCover: 22, headshotRate: 0),
                           modifiers: [], options: ModelOptions(), target: .healthOutOfCover,
                           djtickle: ref(90524, 85400, 1_150_000, 790_650)),
        ValidationScenario(id: "S7 Vigilance + Composure", input: baseAR,
                           modifiers: [.init(modifierID: "vigilance", variantID: "normal", stacks: 1),
                                       .init(modifierID: "composure", variantID: "normal", stacks: 1)],
                           options: ModelOptions(), target: .healthInCover,
                           djtickle: ref(118_720, 135_520, 1_820_000, 1_080_000)),
        ValidationScenario(id: "S8 Glass Cannon + Spotter", input: baseAR,
                           modifiers: [.init(modifierID: "glass-cannon", variantID: "normal", stacks: 1),
                                       .init(modifierID: "spotter", variantID: "normal", stacks: 1)],
                           options: ModelOptions(), target: .healthInCover,
                           djtickle: ref(121_900, 139_150, 1_870_000, 1_110_000)),
        ValidationScenario(id: "S9 Striker 100 stacks", input: baseAR,
                           modifiers: [.init(modifierID: "strikers-gamble", variantID: "four", stacks: 100)],
                           options: ModelOptions(), target: .healthInCover,
                           djtickle: ref(139_920, 159_720, 2_150_000, 1_270_000)),
        ValidationScenario(id: "S10a mag 30 / reload 1.91", input: baseAR, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: ref(84800, 96800, 1_300_000, 769_562)),
        ValidationScenario(id: "S10b mag 45 / reload 2.5",
                           input: with(baseAR) { $0.magazineSize = 45; $0.reloadSeconds = 2.5 }, modifiers: [],
                           options: ModelOptions(), target: .healthInCover, djtickle: ref(84800, 96800, 1_300_000, 811_777)),
        ValidationScenario(id: "S10c mag 60 / reload 3.5",
                           input: with(baseAR) { $0.magazineSize = 60; $0.reloadSeconds = 3.5 }, modifiers: [],
                           options: ModelOptions(), target: .healthInCover, djtickle: ref(84800, 96800, 1_300_000, 796_808)),
        ValidationScenario(id: "D1 Deadeye, ACR",
                           input: with(baseAR) { $0.weaponDamageBonusOnCard = acrCardBonus }, modifiers: [],
                           options: ModelOptions(overdrive: .deadeye), target: .healthInCover,
                           djtickle: ref(103_529, 118_179, 1_590_000, 939_529)),
        ValidationScenario(id: "D1b Deadeye, AK-M card bonus",
                           input: with(baseAR) { $0.weaponDamageBonusOnCard = akmCardBonus }, modifiers: [],
                           options: ModelOptions(overdrive: .deadeye), target: .healthInCover,
                           djtickle: Reference(hitVsArmor: 106_162, hitVsHealth: 121_185, sustainedDPS: 963_420)),
        ValidationScenario(id: "D2 Deadeye, 50 % headshots",
                           input: with(baseAR) { $0.weaponDamageBonusOnCard = acrCardBonus; $0.headshotRate = 50 },
                           modifiers: [], options: ModelOptions(overdrive: .deadeye), target: .healthInCover,
                           djtickle: ref(103_529, 118_179, 2_680_000, 1_580_000)),
        ValidationScenario(id: "D4 Deadeye + 15 % weapon damage",
                           input: with(baseAR) { $0.weaponDamageBonusOnCard = acrCardBonus },
                           modifiers: [.init(modifierID: "in-sync", variantID: "normal", stacks: 1)],
                           options: ModelOptions(overdrive: .deadeye), target: .healthInCover,
                           djtickle: ref(112_894, 128_869, 1_730_000, 1_020_000)),
        ValidationScenario(id: "D4b Deadeye + 15 % total weapon damage",
                           input: with(baseAR) { $0.weaponDamageBonusOnCard = acrCardBonus; $0.totalWeaponDamage = 15 },
                           modifiers: [], options: ModelOptions(overdrive: .deadeye), target: .healthInCover,
                           djtickle: ref(119_058, 135_906, 1_830_000, 1_080_000)),
        ValidationScenario(id: "V1 Vanguard", input: baseAR, modifiers: [],
                           options: ModelOptions(overdrive: .vanguard), target: .healthInCover,
                           djtickle: ref(84800, 96800, 1_300_000, 890_761)),
        ValidationScenario(id: "V2 Vanguard, shotgun vs armor", input: shotgun, modifiers: [],
                           options: ModelOptions(overdrive: .vanguard), target: .armorInCover,
                           djtickle: ref(177_000, 150_000, 507_400, 274_529)),
    ]
}

@Suite("djtickle cross-check scenarios")
struct ValidationScenarioTests {
    static let tolerance = 0.005

    @Test(arguments: ValidationScenario.all)
    func scenario(_ scenario: ValidationScenario) throws {
        let catalog = try ModifierCatalog.bundled()
        let resolution = catalog.resolve(scenario.modifiers)
        #expect(resolution.unknown.isEmpty)
        let report = try DamageEngine.evaluate(scenario.input, modifiers: resolution.active, options: scenario.options)

        let armor = report[Target(layer: .armor, outOfCover: scenario.target.isOutOfCover ?? false)]
        let health = report[Target(layer: .health, outOfCover: scenario.target.isOutOfCover ?? false)]
        let result = report[scenario.target]
        print("""
        VALIDATION | \(scenario.id) | hit vs armor \(Int(armor.body.rounded())) | hit vs health \
        \(Int(health.body.rounded())) | avg hit \(Int(result.averageHit.rounded())) | burst \
        \(Int(result.burstDPS.rounded())) | sustained \(Int(result.sustainedDPS.rounded()))
        """)

        let reference = scenario.djtickle
        func check(_ ours: Double, _ theirs: Double?, _ label: String) {
            guard let theirs else { return }
            // djtickle shows values of 1M and more rounded to 0.01M ("1.30M").
            let displayRounding = theirs >= 1_000_000 ? 5_000 / theirs : 0
            #expect(abs(ours / theirs - 1) <= Self.tolerance + displayRounding,
                    "\(scenario.id) \(label): ours \(ours), djtickle \(theirs)")
        }
        check(armor.body, reference.hitVsArmor, "hit vs armor")
        check(health.body, reference.hitVsHealth, "hit vs health")
        check(result.burstDPS, reference.burstDPS, "burst DPS")
        check(result.sustainedDPS, reference.sustainedDPS, "sustained DPS")
    }
}
