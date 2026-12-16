import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("Scan review")
struct ScanReviewTests {
    private let scan = StatsScan(detections: [
        .init(field: .weaponDamage, values: [97950], issue: nil),
        .init(field: .critChance, values: [30], issue: .partlyReadableLabel),
        .init(field: .rpm, values: [650, 700], issue: .severalValues),
    ])

    @Test func onlyConfidentValuesStartChecked() {
        let review = ScanReview(scan)
        #expect(review.rows.map(\.isChecked) == [true, false, false])
        #expect(review.rows.map(\.chosenValue) == [97950, 30, nil])
        #expect(review.valuesToApply == [.weaponDamage: 97950])
        #expect(review.undetectedFields == [
            .magazineSize, .reloadSeconds, .critDamage, .headshotDamage, .damageToArmor, .damageToHealth,
            .damageToTargetOutOfCover,
        ])
    }

    @Test func checkingAndUncheckingChangesWhatIsApplied() {
        var review = ScanReview(scan)
        review.setChecked(true, for: .critChance)
        review.setChecked(false, for: .weaponDamage)
        #expect(review.valuesToApply == [.critChance: 30])
    }

    @Test func aFieldWithSeveralValuesNeedsOnePicked() {
        var review = ScanReview(scan)
        review.setChecked(true, for: .rpm)
        #expect(review.valuesToApply[.rpm] == nil)
        review.choose(123, for: .rpm)
        #expect(review.valuesToApply[.rpm] == nil, "only a value that was found can be picked")
        review.choose(700, for: .rpm)
        #expect(review.valuesToApply == [.weaponDamage: 97950, .rpm: 700])
    }

    @MainActor
    @Test func applyingWritesOnlyTheCheckedValuesIntoTheBuild() throws {
        let store = CalculatorStore(catalog: try ModifierCatalog.bundled(), weapons: try WeaponCatalog.bundled(),
                                    stateStore: InMemoryCalculatorStateStore(buildA: nil))
        store.applyScannedValues([:])
        #expect(store.isEmpty(.a), "nothing applied leaves the example build alone")

        store.applyScannedValues([.critChance: 42, .rpm: 700])
        var expected = DamageInput.example
        expected.critChance = 42
        expected.rpm = 700
        #expect(store.input == expected)
        #expect(store.build(in: .a).input == expected)
        #expect(!store.isEmpty(.a))
    }
}
