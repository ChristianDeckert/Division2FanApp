import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("Gun picker")
struct GunPickerTests {
    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
        weapons = try WeaponCatalog.bundled()
    }

    private func makeStore(state: CalculatorState? = nil) -> CalculatorStore {
        CalculatorStore(catalog: catalog, weapons: weapons, stateStore: InMemoryCalculatorStateStore(state: state))
    }

    private func gun(_ name: String, _ weaponClass: WeaponClass) throws -> Weapon {
        try #require(weapons.weapon(named: name, of: weaponClass))
    }

    @Test func pickingAGunFillsOnlyClassFireRateMagazineAndReload() throws {
        let store = makeStore()
        let darkness = try gun("The Darkness", .marksmanRifle)
        store.applyWeapon(darkness)
        #expect(store.input.weaponClass == .marksmanRifle)
        #expect(store.input.weaponName == "The Darkness")
        #expect(store.input.rpm == 275)
        #expect(store.input.magazineSize == 20)
        #expect(store.input.reloadSeconds == 4.99)
        var expected = DamageInput.example
        expected.weaponClass = .marksmanRifle
        expected.weaponName = "The Darkness"
        expected.rpm = 275
        expected.magazineSize = 20
        expected.reloadSeconds = 4.99
        #expect(store.input == expected, "weapon damage and every other stat stay as entered")
        #expect(store.selectedWeapon == darkness)
        #expect(store.editedWeaponFields.isEmpty)
    }

    @Test func editingBaseStatsKeepsTheGunAndSaysWhatChanged() throws {
        let store = makeStore()
        let eagleBearer = try gun("Eagle Bearer", .assaultRifle)
        store.applyWeapon(eagleBearer)
        store.input.weaponDamage = 80000
        #expect(store.editedWeaponFields.isEmpty)
        store.input.rpm = 900
        store.input.reloadSeconds = 2
        #expect(store.input.weaponName == "Eagle Bearer")
        #expect(store.editedWeaponFields == [.rpm, .reloadSeconds])
        store.applyWeapon(eagleBearer)
        #expect(store.editedWeaponFields.isEmpty)
        #expect(store.input.weaponDamage == 80000)
    }

    @Test func classPresetAndResetDropTheGun() throws {
        let store = makeStore()
        store.applyWeapon(try gun("Eagle Bearer", .assaultRifle))
        store.applyPreset(.assaultRifle)
        #expect(store.input.weaponName == nil)
        #expect(store.input.rpm == WeaponClass.assaultRifle.profile.rpm)
        #expect(store.selectedWeapon == nil)

        store.applyWeapon(try gun("Eagle Bearer", .assaultRifle))
        store.reset()
        #expect(store.input == .example)
    }

    @Test func clearingTheGunKeepsItsValues() throws {
        let store = makeStore()
        store.applyWeapon(try gun("Bullet King", .lightMachineGun))
        store.clearWeapon()
        #expect(store.input.weaponName == nil)
        #expect(store.input.weaponClass == .lightMachineGun)
        #expect(store.input.magazineSize == 1000)
        #expect(store.input.reloadSeconds == 0)
        #expect(store.editedWeaponFields.isEmpty)
    }

    @Test func savesAndRestoresTheGun() throws {
        let suite = "GunPickerTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = CalculatorStore(catalog: catalog, weapons: weapons,
                                    stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        first.applyWeapon(try gun("Lady Death", .submachineGun))
        first.input.magazineSize = 40
        first.saveNow()

        let second = CalculatorStore(catalog: catalog, weapons: weapons,
                                     stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(second.restoreNotice == nil)
        #expect(second.selectedWeapon?.name == "Lady Death")
        #expect(second.editedWeaponFields == [.magazineSize])
    }

    @Test func unknownSavedGunIsDroppedAndReported() throws {
        var state = CalculatorState.initial
        state.input.weaponName = "Prototype Gun"
        state.input.rpm = 777
        let stateStore = InMemoryCalculatorStateStore(state: state)
        let store = CalculatorStore(catalog: catalog, weapons: weapons, stateStore: stateStore)
        #expect(store.input.weaponName == nil)
        #expect(store.input.rpm == 777)
        #expect(store.restoreNotice == CalculatorStore.RestoreNotice(unknownWeaponName: "Prototype Gun"))
        #expect(stateStore.state?.input.weaponName == nil, "the cleaned state is saved right away")
    }

    @Test func gunSavedUnderAnotherClassIsReported() {
        var state = CalculatorState.initial
        state.input.weaponClass = .rifle
        state.input.weaponName = "Eagle Bearer"
        let store = makeStore(state: state)
        #expect(store.input.weaponName == nil)
        #expect(store.restoreNotice?.unknownWeaponName == "Eagle Bearer")
    }
}
