import Foundation
import Testing
@testable import DamageEngine

/// The cross-check scenarios from Docs/Validation.md. Each scenario holds the values djtickle's
/// calculator reports for the same build; while a value is still `nil` the scenario only records
/// our own numbers (printed in the test log) and asserts nothing about djtickle.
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

    static func with(_ base: DamageInput, _ change: (inout DamageInput) -> Void) -> DamageInput {
        var copy = base
        change(&copy)
        return copy
    }

    static let none = Reference()

    static let all: [ValidationScenario] = [
        ValidationScenario(id: "S1 plain AR", input: baseAR, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S2 crit chance 70 % capped",
                           input: with(baseAR) { $0.critChance = 70 }, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S3 Redline cap 85 %",
                           input: with(baseAR) { $0.critChance = 70 }, modifiers: [],
                           options: ModelOptions(redlineOverdrive: true), target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S4 MMR 100 % headshots",
                           input: DamageInput(weaponClass: .marksmanRifle, weaponDamage: 400_000, rpm: 60,
                                              magazineSize: 7, reloadSeconds: 3.98, critChance: 20, critDamage: 60,
                                              headshotDamage: 171, damageToArmor: 6, damageToHealth: 0,
                                              headshotRate: 100),
                           modifiers: [], options: ModelOptions(), target: .armorInCover, djtickle: none),
        ValidationScenario(id: "S5 shotgun vs armor",
                           input: DamageInput(weaponClass: .shotgun, weaponDamage: 150_000, rpm: 160,
                                              magazineSize: 7, reloadSeconds: 3.34, critChance: 15, critDamage: 50,
                                              headshotDamage: 45, damageToArmor: 18, headshotRate: 0),
                           modifiers: [], options: ModelOptions(), target: .armorInCover, djtickle: none),
        ValidationScenario(id: "S6 LMG out of cover",
                           input: DamageInput(weaponClass: .lightMachineGun, weaponDamage: 70000, rpm: 700,
                                              magazineSize: 100, reloadSeconds: 3.85, critChance: 25,
                                              critDamage: 60, headshotDamage: 65, damageToArmor: 6,
                                              damageToTargetOutOfCover: 22, headshotRate: 0),
                           modifiers: [], options: ModelOptions(), target: .healthOutOfCover, djtickle: none),
        ValidationScenario(id: "S7 Vigilance + Composure", input: baseAR,
                           modifiers: [.init(modifierID: "vigilance", variantID: "normal", stacks: 1),
                                       .init(modifierID: "composure", variantID: "normal", stacks: 1)],
                           options: ModelOptions(), target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S8 Glass Cannon + Spotter", input: baseAR,
                           modifiers: [.init(modifierID: "glass-cannon", variantID: "normal", stacks: 1),
                                       .init(modifierID: "spotter", variantID: "normal", stacks: 1)],
                           options: ModelOptions(), target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S9 Striker 100 stacks", input: baseAR,
                           modifiers: [.init(modifierID: "strikers-gamble", variantID: "four", stacks: 100)],
                           options: ModelOptions(), target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S10a mag 30 / reload 1.91", input: baseAR, modifiers: [], options: ModelOptions(),
                           target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S10b mag 45 / reload 2.5",
                           input: with(baseAR) { $0.magazineSize = 45; $0.reloadSeconds = 2.5 }, modifiers: [],
                           options: ModelOptions(), target: .healthInCover, djtickle: none),
        ValidationScenario(id: "S10c mag 60 / reload 3.5",
                           input: with(baseAR) { $0.magazineSize = 60; $0.reloadSeconds = 3.5 }, modifiers: [],
                           options: ModelOptions(), target: .healthInCover, djtickle: none),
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
            #expect(abs(ours / theirs - 1) <= Self.tolerance, "\(scenario.id) \(label): ours \(ours), djtickle \(theirs)")
        }
        check(armor.body, reference.hitVsArmor, "hit vs armor")
        check(health.body, reference.hitVsHealth, "hit vs health")
        check(result.burstDPS, reference.burstDPS, "burst DPS")
        check(result.sustainedDPS, reference.sustainedDPS, "sustained DPS")
    }
}
