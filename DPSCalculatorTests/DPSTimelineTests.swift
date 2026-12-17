import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("DPS over time")
struct DPSTimelineTests {
    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    init() throws {
        catalog = try ModifierCatalog.bundled()
        weapons = try WeaponCatalog.bundled()
    }

    private func makeStore(_ stateStore: any CalculatorStateStore = InMemoryCalculatorStateStore()) -> CalculatorStore {
        CalculatorStore(catalog: catalog, weapons: weapons, stateStore: stateStore)
    }

    private func english(_ resource: LocalizedStringResource) -> String {
        var resource = resource
        resource.locale = Locale(identifier: "en")
        return String(localized: resource)
    }

    @Test func followsTheSelectedTargetAndMatchesItsSustainedDPS() throws {
        let store = makeStore()
        for target in Target.allCases {
            store.selectedTarget = target
            let timeline = try store.timeline(seconds: 30).get()
            let report = try #require(store.report)
            #expect(timeline.target == target)
            #expect(timeline.sustainedDPS == report[target].sustainedDPS)
            #expect(timeline.points.count == 30)
        }
    }

    @Test func withoutStackingTalentsNothingBuildsUp() throws {
        let timeline = try makeStore().timeline(seconds: 30).get()
        #expect(timeline.rampingModifiers.isEmpty)
        #expect(english(timeline.summary) == "No stacks to build up: full damage from the first shot.")
    }

    @Test func strikersGambleBuildsUpOverTheFirstMagazines() throws {
        let store = makeStore()
        store.setActive(true, modifier: try #require(catalog.definition(id: "strikers-gamble")))
        let timeline = try store.timeline(seconds: 30).get()
        #expect(timeline.rampingModifiers.map(\.id) == ["strikers-gamble"])
        let second = try #require(timeline.firstSecondHolding(DamageTimeline.summaryFraction))
        #expect(second > 1)
        #expect(english(timeline.summary) == "Reaches 95\u{00A0}% of sustained DPS after \(second)\u{00A0}s.")
        let full = try #require(timeline.stacksFullSeconds)
        #expect(timeline.stacksFullText == full.secondsText)
    }

    @Test func rifleWithoutHeadshotsNeverReachesItsRiflemanStacks() throws {
        let store = makeStore()
        store.applyPreset(.rifle)
        store.input.headshotRate = 0
        store.setActive(true, modifier: try #require(catalog.definition(id: "rifleman")))
        let timeline = try store.timeline(seconds: 15).get()
        #expect(timeline.stacksFullSeconds == nil)
        #expect(english(timeline.summary) == "Stays below 95\u{00A0}% of sustained DPS for all 15\u{00A0}s.")
        #expect(timeline.stacksFullText == String(localized: "Not within \(15)\u{00A0}s"))
    }

    @Test func absurdRateOfFireIsReportedInsteadOfCharted() {
        let store = makeStore()
        store.input.rpm = 10_000_000
        store.input.magazineSize = 1_000_000
        #expect(throws: TimelineError.tooManySteps(limit: DamageTimeline.stepLimit)) {
            try store.timeline(seconds: 30).get()
        }
        #expect(english(TimelineError.tooManySteps(limit: 20_000).message)
            == "Too many shots to chart: more than 20,000 shots and reloads.")
    }

    /// Selections saved by build 12 carry no ramp data; the catalog supplies it on load.
    @Test func stackingTalentSavedByBuild12Ramps() throws {
        let suite = "DPSTimelineTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let saved = """
        {"version":1,"input":{"weaponClass":"assaultRifle","weaponDamage":5000,"rpm":650,"magazineSize":30,
        "reloadSeconds":2.17,"critChance":30,"critDamage":80,"headshotDamage":110,"damageToArmor":8,
        "damageToHealth":5,"damageToTargetOutOfCover":10,"weaponDamageBonusOnCard":0,"totalWeaponDamage":0,
        "amplifiedDamage":0,"headshotRate":0,"armorShare":60,"outOfCoverShare":70},
        "selections":[{"modifierID":"obliterate","variantID":"normal","stacks":20}],
        "options":{"redlineOverdrive":false,"totalWeaponDamageIsSeparateMultiplier":true},
        "selectedTarget":"mixed"}
        """
        defaults.set(Data(saved.utf8), forKey: UserDefaultsCalculatorStateStore.legacyKey)

        let store = makeStore(UserDefaultsCalculatorStateStore(defaults: defaults))
        #expect(store.restoreNotice == nil)
        let timeline = try store.timeline(seconds: 30).get()
        #expect(timeline.rampingModifiers.map(\.id) == ["obliterate"])
        // 20 expected crits at 30 % crit chance take 67 shots: the third magazine.
        let full = try #require(timeline.stacksFullSeconds)
        let report = try #require(store.report)
        let cycle = report.timeToEmptySeconds + report.effectiveReloadSeconds
        #expect(full > 2 * cycle)
        #expect(full < 2 * cycle + report.timeToEmptySeconds)
    }
}
