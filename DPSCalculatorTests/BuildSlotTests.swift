import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("Build slots")
struct BuildSlotTests {
    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
        weapons = try WeaponCatalog.bundled()
    }

    private func makeStore(_ stateStore: any CalculatorStateStore = InMemoryCalculatorStateStore()) -> CalculatorStore {
        CalculatorStore(catalog: catalog, weapons: weapons, stateStore: stateStore)
    }

    private func modifier(_ id: String) throws -> ModifierDefinition {
        try #require(catalog.definition(id: id))
    }

    @Test func emptySlotsShowTheExampleBuildUntilSomethingChanges() {
        let store = makeStore()
        #expect(BuildSlot.allCases.allSatisfy(store.isEmpty))
        store.input.critChance = 42
        #expect(!store.isEmpty(.a))

        store.selectBuild(.b)
        #expect(store.selectedSlot == .b)
        #expect(store.input == .example)
        #expect(store.isEmpty(.b), "looking at a slot does not fill it")
        store.selectBuild(.a)
        #expect(store.input.critChance == 42)
        #expect(store.isEmpty(.b))
    }

    @Test func eachSlotKeepsItsOwnInputsModifiersAndOptions() throws {
        let store = makeStore()
        store.input.critChance = 42
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.selectBuild(.c)
        store.input.weaponDamage = 90000
        store.options.overdrive = .deadeye

        store.selectBuild(.a)
        #expect(store.input.critChance == 42)
        #expect(store.input.weaponDamage == DamageInput.example.weaponDamage)
        #expect(store.selections.map(\.modifierID) == ["glass-cannon"])
        #expect(store.options.overdrive == OverdriveEvent.none)

        store.selectBuild(.c)
        #expect(store.input.weaponDamage == 90000)
        #expect(store.selections.isEmpty)
        #expect(store.options.overdrive == .deadeye)
    }

    @Test func theTargetStaysWhenSwitchingBuilds() {
        let store = makeStore()
        store.selectedTarget = .armorInCover
        store.selectBuild(.d)
        #expect(store.selectedTarget == .armorInCover)
    }

    @Test func switchingBuildsClearsTheSlotReplacementBanner() throws {
        let store = makeStore()
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.setActive(true, modifier: try modifier("spotter"))
        #expect(!store.slotReplacements.isEmpty)
        store.selectBuild(.b)
        #expect(store.slotReplacements.isEmpty)
    }

    @Test func renameTrimsAndAnEmptyNameClearsIt() {
        let store = makeStore()
        store.rename(.a, to: "  Striker AR ")
        #expect(store.currentBuild.name == "Striker AR")
        #expect(!store.isEmpty(.a), "naming an empty slot keeps it")
        store.rename(.a, to: " ")
        #expect(store.currentBuild.name == nil)

        store.rename(.c, to: "Later")
        #expect(store.build(in: .c).name == "Later")
        #expect(store.build(in: .c).input == .example)
        #expect(store.selectedSlot == .a)
    }

    @Test func duplicateCopiesTheBuildAndSwitchesToTheCopy() throws {
        let store = makeStore()
        store.rename(.a, to: "Base")
        store.input.critChance = 55
        store.setActive(true, modifier: try modifier("vigilance"))
        store.duplicate(.a, into: .c)
        #expect(store.selectedSlot == .c)
        #expect(store.currentBuild == store.build(in: .a))
        #expect(store.currentBuild.name == "Base")

        store.input.critChance = 10
        #expect(store.build(in: .a).input.critChance == 55, "the copy is independent")
    }

    @Test func duplicateIntoTheSelectedSlotLoadsTheCopy() {
        let store = makeStore()
        store.selectBuild(.b)
        store.input.rpm = 900
        store.selectBuild(.a)
        store.duplicate(.b, into: .a)
        #expect(store.selectedSlot == .a)
        #expect(store.input.rpm == 900)
    }

    @Test func resetEmptiesTheSlot() throws {
        let store = makeStore()
        store.rename(.a, to: "Gone")
        store.input.critChance = 42
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.selectBuild(.b)
        store.input.rpm = 900

        store.resetBuild(.a)
        #expect(store.isEmpty(.a))
        #expect(store.selectedSlot == .b)
        #expect(store.input.rpm == 900, "resetting another slot leaves the current build alone")

        store.resetBuild(.b)
        #expect(store.isEmpty(.b))
        #expect(store.currentBuild == .example)
    }

    @Test func toolbarResetEmptiesTheCurrentBuildAndResetsTheTarget() {
        let store = makeStore()
        store.input.critChance = 42
        store.selectedTarget = .healthOutOfCover
        store.selectBuild(.b)
        store.input.rpm = 900
        store.reset()
        #expect(store.isEmpty(.b))
        #expect(store.input == .example)
        #expect(store.selectedTarget == .mixed)
        #expect(!store.isEmpty(.a))
    }

    @Test func importReplacesTheSlotAndSelectsIt() {
        let store = makeStore()
        store.selectBuild(.b)
        store.input.rpm = 900
        store.selectBuild(.a)
        var imported = Build.example
        imported.name = "Imported"
        imported.input.critChance = 12
        store.importBuild(imported, into: .b)
        #expect(store.selectedSlot == .b)
        #expect(store.currentBuild == imported)
        #expect(store.firstEmptySlot == .a)
    }

    @Test func compareListsTheCurrentAndEveryFilledBuild() throws {
        let store = makeStore()
        store.selectBuild(.c)
        store.setActive(true, modifier: try modifier("glass-cannon"))
        store.selectBuild(.b)

        let summaries = store.buildSummaries()
        #expect(summaries.map(\.slot) == [.b, .c], "B is current, C holds a build, A and D are empty")
        let current = try #require(summaries[0].report)[.mixed]
        let withGlassCannon = try #require(summaries[1].report)[.mixed]
        // Glass Cannon amplifies every hit by 25 %, so every value of C is 1.25 times B's.
        #expect(abs(withGlassCannon.sustainedDPS / current.sustainedDPS - 1.25) < 1e-12)
        #expect(abs(withGlassCannon.burstDPS / current.burstDPS - 1.25) < 1e-12)
        #expect(abs(withGlassCannon.averageHit / current.averageHit - 1.25) < 1e-12)
    }

    @Test func compareShowsInvalidBuildsWithoutNumbers() {
        let store = makeStore()
        store.selectBuild(.b)
        store.input.weaponDamage = 0
        store.selectBuild(.a)
        let invalid = store.buildSummaries().first { $0.slot == .b }
        #expect(invalid?.report == nil)
    }

    // MARK: - Saving

    @Test func savesAndRestoresAllSlotsThroughUserDefaults() throws {
        let suite = "BuildSlotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        first.rename(.a, to: "Rifle")
        first.applyPreset(.rifle)
        first.selectBuild(.d)
        first.setActive(true, modifier: try modifier("vigilance"))
        first.selectedTarget = .healthInCover
        first.saveNow()

        let second = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(second.restoreNotice == nil)
        #expect(second.selectedSlot == .d)
        #expect(second.selectedTarget == .healthInCover)
        #expect(second.selections.map(\.modifierID) == ["vigilance"])
        #expect(second.build(in: .a).name == "Rifle")
        #expect(second.build(in: .a).input.weaponClass == .rifle)
        #expect(second.isEmpty(.b) && second.isEmpty(.c))
    }

    /// The v1 state of builds 11 and 12: no accuracy, gun or overdrive event yet.
    private static let build12State = """
    {"version":1,"input":{"weaponClass":"lightMachineGun","weaponDamage":70000,"rpm":700,"magazineSize":100,
    "reloadSeconds":3.85,"critChance":25,"critDamage":60,"headshotDamage":65,"damageToArmor":6,
    "damageToHealth":0,"damageToTargetOutOfCover":22,"weaponDamageBonusOnCard":0,"totalWeaponDamage":0,
    "amplifiedDamage":0,"headshotRate":10,"armorShare":60,"outOfCoverShare":70},
    "selections":[{"modifierID":"glass-cannon","variantID":"perfect","stacks":1}],
    "options":{"redlineOverdrive":false,"totalWeaponDamageIsSeparateMultiplier":false},
    "selectedTarget":"healthOutOfCover"}
    """

    @Test func migratesTheBuild12StateIntoSlotA() throws {
        let suite = "BuildSlotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(Self.build12State.utf8), forKey: UserDefaultsCalculatorStateStore.legacyKey)

        let store = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.restoreNotice == nil)
        #expect(store.selectedSlot == .a)
        #expect(store.selectedTarget == .healthOutOfCover)
        #expect(store.input.weaponClass == .lightMachineGun)
        #expect(store.input.damageToTargetOutOfCover == 22)
        #expect(store.input.accuracy == 100)
        #expect(store.options == ModelOptions(overdrive: .none, totalWeaponDamageIsSeparateMultiplier: false))
        #expect(store.selections == [ModifierSelection(modifierID: "glass-cannon", variantID: "perfect", stacks: 1)])
        #expect(store.currentBuild.name == nil)
        #expect([BuildSlot.b, .c, .d].allSatisfy(store.isEmpty))

        store.saveNow()
        let saved = try #require(defaults.data(forKey: UserDefaultsCalculatorStateStore.key))
        let document = try JSONDecoder().decode(BuildsDocument.self, from: saved)
        #expect(document.version == 2)
        #expect(document.builds[.a] == store.currentBuild)
        #expect(defaults.data(forKey: UserDefaultsCalculatorStateStore.legacyKey) != nil,
                "the v1 state stays for an older build")

        store.input.critChance = 40
        store.saveNow()
        let relaunched = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(relaunched.input.critChance == 40, "the v2 document wins over the v1 state")
    }

    @Test func corruptV2DocumentIsReportedAndNotReplacedByTheV1State() throws {
        let suite = "BuildSlotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(Self.build12State.utf8), forKey: UserDefaultsCalculatorStateStore.legacyKey)
        defaults.set(Data("not json".utf8), forKey: UserDefaultsCalculatorStateStore.key)

        let store = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.restoreNotice?.stateWasReset == true)
        #expect(store.input == .example)
    }

    @Test func unknownDocumentVersionIsReported() throws {
        let suite = "BuildSlotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data(#"{"version":3,"slots":[]}"#.utf8), forKey: UserDefaultsCalculatorStateStore.key)

        #expect(throws: UnsupportedStateVersionError.self) {
            try UserDefaultsCalculatorStateStore(defaults: defaults).load()
        }
        #expect(makeStore(UserDefaultsCalculatorStateStore(defaults: defaults)).restoreNotice?.stateWasReset == true)
    }

    @Test func unreadableDocumentIsKeptWhenTheResetStateIsSaved() throws {
        let suite = "BuildSlotTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let newer = Data(#"{"version":3,"slots":[]}"#.utf8)
        defaults.set(newer, forKey: UserDefaultsCalculatorStateStore.key)

        let store = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        store.rename(.a, to: "After reset")
        store.saveNow()

        #expect(defaults.data(forKey: UserDefaultsCalculatorStateStore.key) != newer)
        #expect(defaults.data(forKey: UserDefaultsCalculatorStateStore.unreadableKey) == newer)
    }

    @Test func everySavedBuildIsCleanedUpOnLaunch() {
        var withUnknownModifier = Build.example
        withUnknownModifier.selections = [ModifierSelection(modifierID: "removed-talent", variantID: "normal", stacks: 1)]
        var withUnknownGun = Build.example
        withUnknownGun.input.weaponName = "Prototype Gun"
        let document = BuildsDocument(builds: [.b: withUnknownModifier, .d: withUnknownGun],
                                      selectedSlot: .a, selectedTarget: .mixed)
        let stateStore = InMemoryCalculatorStateStore(document: document)

        let store = makeStore(stateStore)
        #expect(store.restoreNotice == CalculatorStore.RestoreNotice(droppedModifierCount: 1,
                                                                     unknownWeaponNames: ["Prototype Gun"]))
        #expect(store.build(in: .b).selections.isEmpty)
        #expect(store.build(in: .d).input.weaponName == nil)
        #expect(stateStore.document?.builds[.b]?.selections.isEmpty == true, "the cleaned builds are saved")
        #expect(store.isEmpty(.a))
    }
}
