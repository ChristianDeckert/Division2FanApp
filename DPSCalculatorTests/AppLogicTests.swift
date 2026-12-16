import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("Video rotation")
struct VideoRotationTests {
    @Test func continuesTheV1Order() {
        #expect(VideoRotation.next(after: nil) == .darkzoneEast)
        #expect(VideoRotation.next(after: "division2-dz-east") == .streets)
        #expect(VideoRotation.next(after: "division2-streets") == .night)
        #expect(VideoRotation.next(after: "division2-night") == .darkzoneEast)
    }

    @Test func allVideosAreBundled() {
        for video in BackgroundVideo.allCases {
            #expect(video.url != nil, "\(video.rawValue) missing")
        }
    }
}

@Suite("Calculator store")
struct CalculatorStoreTests {
    let catalog: ModifierCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
    }

    @Test func startsWithTheExampleBuild() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        #expect(store.input == .example)
        #expect(store.restoreNotice == nil)
        let report = try #require(store.report)
        #expect(report[.healthInCover].averageHit == 6510)
    }

    @Test func invalidInputProducesIssuesInsteadOfNumbers() {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        store.input.weaponDamage = 0
        #expect(store.report == nil)
        #expect(store.issues.map(\.field) == [.weaponDamage])
    }

    @Test func glassCannonRaisesEveryTargetByTwentyFivePercent() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let before = try #require(store.report)
        let glassCannon = try #require(catalog.definition(id: "glass-cannon"))
        store.setActive(true, modifier: glassCannon)
        let after = try #require(store.report)
        for target in Target.allCases {
            #expect(abs(after[target].sustainedDPS / before[target].sustainedDPS - 1.25) < 1e-9)
        }
        #expect(abs((store.dpsGain(of: glassCannon) ?? 0) - 0.25) < 1e-9)
    }

    @Test func activatingAStackingModifierStartsAtMaxStacks() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let striker = try #require(catalog.definition(id: "strikers-gamble"))
        store.setActive(true, modifier: striker)
        #expect(store.selection(for: striker)?.stacks == 100)
        store.setVariant("both", for: striker)
        store.setStacks(200, for: striker)
        store.setVariant("four", for: striker)
        #expect(store.selection(for: striker)?.stacks == 100)
    }

    @Test func weaponPresetFillsOnlyFireRateMagazineAndReload() {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        store.applyPreset(.rifle)
        #expect(store.input.weaponClass == .rifle)
        #expect(store.input.rpm == 320)
        #expect(store.input.magazineSize == 20)
        #expect(store.input.headshotDamage == DamageInput.example.headshotDamage)
        #expect(store.input.critDamage == DamageInput.example.critDamage)
    }

    @Test func unreadableSavedStateIsResetAndReported() {
        struct Broken: Error {}
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore(loadError: Broken()))
        #expect(store.input == .example)
        #expect(store.restoreNotice == CalculatorStore.RestoreNotice(stateWasReset: true, droppedModifierCount: 0))
    }

    @Test func unknownSavedModifiersAreDroppedAndReported() {
        var state = CalculatorState.initial
        state.selections = [
            ModifierSelection(modifierID: "glass-cannon", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "removed-talent", variantID: "normal", stacks: 1),
        ]
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore(state: state))
        #expect(store.selections.map(\.modifierID) == ["glass-cannon"])
        #expect(store.restoreNotice == CalculatorStore.RestoreNotice(stateWasReset: false, droppedModifierCount: 1))
    }

    @Test func savesAndRestoresThroughUserDefaults() throws {
        let suite = "CalculatorStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = CalculatorStore(catalog: catalog, stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        first.input.critChance = 42
        first.input.accuracy = 75
        first.options.overdrive = .deadeye
        first.selectedTarget = .armorOutOfCover
        first.setActive(true, modifier: try #require(catalog.definition(id: "vigilance")))
        first.saveNow()

        let second = CalculatorStore(catalog: catalog, stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(second.input.critChance == 42)
        #expect(second.input.accuracy == 75)
        #expect(second.options.overdrive == .deadeye)
        #expect(second.selectedTarget == .armorOutOfCover)
        #expect(second.selections.map(\.modifierID) == ["vigilance"])
        #expect(second.restoreNotice == nil)
    }

    @Test func restoresStateSavedByBuild12() throws {
        let suite = "CalculatorStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = """
        {"version":1,"input":{"weaponClass":"rifle","weaponDamage":90000,"rpm":320,"magazineSize":20,
        "reloadSeconds":2.45,"critChance":42,"critDamage":120,"headshotDamage":80,"damageToArmor":6,
        "damageToHealth":0,"damageToTargetOutOfCover":0,"weaponDamageBonusOnCard":0,"totalWeaponDamage":0,
        "amplifiedDamage":0,"headshotRate":30,"armorShare":60,"outOfCoverShare":70},
        "selections":[{"modifierID":"vigilance","variantID":"normal","stacks":1}],
        "options":{"redlineOverdrive":true,"totalWeaponDamageIsSeparateMultiplier":true},
        "selectedTarget":"armorOutOfCover"}
        """
        defaults.set(Data(saved.utf8), forKey: UserDefaultsCalculatorStateStore.key)

        let store = CalculatorStore(catalog: catalog, stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.restoreNotice == nil)
        #expect(store.input.weaponClass == .rifle)
        #expect(store.input.critChance == 42)
        #expect(store.input.accuracy == 100)
        #expect(store.options.overdrive == .redline)
        #expect(store.selectedTarget == .armorOutOfCover)
        #expect(store.selections.map(\.modifierID) == ["vigilance"])
        #expect(try #require(store.report).critChanceCap == 85)
    }

    @Test func overdriveEventAndAccuracyReachTheReport() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let plain = try #require(store.report)
        store.options.overdrive = .vanguard
        #expect(abs(try #require(store.report).effectiveReloadSeconds - plain.effectiveReloadSeconds / 1.5) < 1e-9)
        store.input.accuracy = 50
        let halved = try #require(store.report)[.healthInCover]
        #expect(halved.averageHit == plain[.healthInCover].averageHit)
        #expect(abs(halved.burstDPS - plain[.healthInCover].burstDPS / 2) < 1e-6)
    }

    @Test func corruptUserDefaultsDataIsReported() throws {
        let suite = "CalculatorStoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("not json".utf8), forKey: UserDefaultsCalculatorStateStore.key)

        let store = CalculatorStore(catalog: catalog, stateStore: UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.restoreNotice?.stateWasReset == true)
    }
}

@Suite("Launch reveal")
struct LaunchRevealTests {
    @Test func revealsAfterTheShowcase() async throws {
        let launchReveal = LaunchReveal()
        launchReveal.start(after: .milliseconds(50))
        #expect(!launchReveal.isRevealed)
        try await Task.sleep(for: .milliseconds(500))
        #expect(launchReveal.isRevealed)
    }

    @Test func tapRevealsImmediately() {
        let launchReveal = LaunchReveal()
        launchReveal.start(after: .seconds(60))
        launchReveal.reveal()
        #expect(launchReveal.isRevealed)
    }
}

@Suite("Modifier selection rules")
struct ModifierSelectionRuleTests {
    let catalog: ModifierCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
    }

    @Test func upgradingAMaxedGearSetKeepsItMaxed() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let striker = try #require(catalog.definition(id: "strikers-gamble"))
        store.setActive(true, modifier: striker)
        let fourPiece = try #require(store.report)[.mixed].sustainedDPS
        store.setVariant("chest", for: striker)
        #expect(store.selection(for: striker)?.stacks == 200)
        #expect(try #require(store.report)[.mixed].sustainedDPS > fourPiece)
    }

    @Test func partialStacksAreKeptWhenSwitchingVariant() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let optimist = try #require(catalog.definition(id: "optimist"))
        store.setActive(true, modifier: optimist)
        #expect(store.selection(for: optimist)?.stacks == 5)
        store.setVariant("perfect", for: optimist)
        #expect(store.selection(for: optimist)?.stacks == 5)
    }

    @Test func modifiersForAnotherWeaponClassAreLeftOut() throws {
        let store = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
        let plainSMG = try {
            let probe = CalculatorStore(catalog: catalog, stateStore: InMemoryCalculatorStateStore())
            probe.applyPreset(.submachineGun)
            return try #require(probe.report)[.mixed].sustainedDPS
        }()
        let strega = try #require(catalog.definition(id: "strega"))
        store.setActive(true, modifier: strega)
        store.applyPreset(.submachineGun)
        #expect(store.isActive(strega))
        #expect(!store.isApplicable(strega))
        #expect(store.dpsGain(of: strega) == nil)
        #expect(try #require(store.report)[.mixed].sustainedDPS == plainSMG)
        store.applyPreset(.assaultRifle)
        #expect((store.dpsGain(of: strega) ?? 0) > 0)
    }
}
