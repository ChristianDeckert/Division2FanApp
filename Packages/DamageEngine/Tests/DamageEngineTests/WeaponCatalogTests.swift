import Foundation
import Testing
@testable import DamageEngine

@Suite("Bundled gun list")
struct WeaponCatalogTests {
    let catalog: WeaponCatalog

    init() throws {
        catalog = try WeaponCatalog.bundled()
    }

    @Test func recordsTheDatasetItCameFrom() {
        #expect(catalog.dataDate == "2026-11-27")
        #expect(catalog.source.url.absoluteString == "https://github.com/div2hub/game-data")
        #expect(catalog.weapons.count == 292)
    }

    @Test(arguments: WeaponClass.allCases)
    func everyClassHasRegularNamedAndExoticGuns(_ weaponClass: WeaponClass) {
        let rarities = Set(catalog.weapons(of: weaponClass).map(\.rarity))
        #expect(rarities == [.regular, .named, .exotic])
    }

    @Test(arguments: WeaponClass.allCases)
    func namesAreUniqueWithinAClass(_ weaponClass: WeaponClass) {
        let names = catalog.weapons(of: weaponClass).map(\.name)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
    }

    @Test func baseStatsArePositive() {
        for weapon in catalog.weapons {
            #expect(weapon.rpm > 0, "\(weapon.id)")
            #expect(weapon.magazineSize > 0, "\(weapon.id)")
            // Bullet King never reloads; its reload time is 0 in the dataset.
            if weapon.name == "Bullet King" {
                #expect(weapon.reloadSeconds == 0)
            } else {
                #expect(weapon.reloadSeconds > 0, "\(weapon.id)")
            }
        }
    }

    /// Values from div2hub/game-data assault_rifles.csv and mmrs.csv.
    @Test func looksUpGunsByClassAndName() throws {
        let eagleBearer = try #require(catalog.weapon(named: "Eagle Bearer", of: .assaultRifle))
        #expect(eagleBearer.rarity == .exotic)
        #expect(eagleBearer.rpm == 850)
        #expect(eagleBearer.magazineSize == 30)
        #expect(eagleBearer.reloadSeconds == 2.34)
        #expect(try #require(catalog.weapon(named: "The Darkness", of: .marksmanRifle)).rarity == .named)
        #expect(catalog.weapon(named: "Eagle Bearer", of: .rifle) == nil)
        #expect(catalog.weapon(named: "eagle bearer", of: .assaultRifle) == nil)
    }

    /// `WeaponClass.profile` documents its RPM, magazine and reload as the medians of the
    /// regular guns of that class in the same dataset.
    @Test(arguments: WeaponClass.allCases)
    func classPresetsAreTheMediansOfTheRegularGuns(_ weaponClass: WeaponClass) {
        let regular = catalog.weapons(of: weaponClass).filter { $0.rarity == .regular }
        func median(_ values: [Double]) -> Double {
            let sorted = values.sorted()
            let middle = sorted.count / 2
            return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
        }
        let profile = weaponClass.profile
        #expect(median(regular.map(\.rpm)) == profile.rpm)
        #expect(median(regular.map(\.magazineSize)) == profile.magazineSize)
        // The profile rounds the reload median to two decimals (2.165 → 2.17).
        #expect(abs(median(regular.map(\.reloadSeconds)) - profile.reloadSeconds) <= 0.005 + 1e-9)
    }

    @Test func reportsWhichBaseStatsWereEdited() throws {
        let gun = try #require(catalog.weapon(named: "Eagle Bearer", of: .assaultRifle))
        var input = DamageInput.example
        input.rpm = gun.rpm
        input.magazineSize = gun.magazineSize
        input.reloadSeconds = gun.reloadSeconds
        #expect(gun.editedFields(in: input).isEmpty)

        input.weaponDamage = 1
        input.critChance = 60
        #expect(gun.editedFields(in: input).isEmpty, "only rate of fire, magazine and reload count")

        input.rpm = 900
        #expect(gun.editedFields(in: input) == [.rpm])
        input.magazineSize = 40
        input.reloadSeconds = 2.5
        #expect(gun.editedFields(in: input) == [.rpm, .magazineSize, .reloadSeconds])
    }
}
