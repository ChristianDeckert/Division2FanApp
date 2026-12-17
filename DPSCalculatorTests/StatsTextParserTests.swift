import CoreGraphics
import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

/// Line sets shaped like Vision's output for a Weapon Stats screenshot: labels on the left,
/// values right-aligned on the same row, boxes in pixels with the origin at the top left.
private enum Page {
    static func line(_ text: String, left: CGFloat, top: CGFloat, width: CGFloat, height: CGFloat = 40) -> RecognizedLine {
        RecognizedLine(text, box: CGRect(x: left, y: top, width: width, height: height))
    }

    static func row(_ label: String, _ value: String, top: CGFloat) -> [RecognizedLine] {
        [line(label, left: 60, top: top, width: 520), line(value, left: 900, top: top, width: 200)]
    }

    static let english: [RecognizedLine] = [
        line("ACR", left: 60, top: 120, width: 140, height: 50),
        line("WEAPON DAMAGE", left: 60, top: 300, width: 360),
        line("97,950", left: 60, top: 350, width: 420, height: 100),
    ] + row("Critical Hit Chance", "30.0%", top: 520)
        + row("Critical Hit Damage", "80.0%", top: 580)
        + row("Headshot Damage", "110.0%", top: 640)
        + row("Damage to Armor", "8.0%", top: 700)
        + row("Damage to Health", "5.0%", top: 760)
        + row("Damage to Target out of Cover", "10.0%", top: 820)
        + row("RPM", "650", top: 880)
        + row("Magazine Size", "30", top: 940)
        + row("Reload Speed", "2.17 s", top: 1000)
        + row("Optimal Range", "32 m", top: 1060)
        + row("Accuracy", "56", top: 1120)
        + row("Stability", "44", top: 1180)

    static let german: [RecognizedLine] = [
        line("ACR", left: 60, top: 120, width: 140, height: 50),
        line("WAFFENSCHADEN", left: 60, top: 300, width: 360),
        line("97.950", left: 60, top: 350, width: 420, height: 100),
    ] + row("Krit. Trefferchance", "30,0 %", top: 520)
        + row("Krit. Trefferschaden", "80,0 %", top: 580)
        + row("Kopfschussschaden", "110,0 %", top: 640)
        + row("Schaden an Rüstung", "8,0 %", top: 700)
        + row("Schaden an Gesundheit", "5,0 %", top: 760)
        + row("Schaden an Zielen außerhalb der Deckung", "10,0 %", top: 820)
        + row("Feuerrate", "650 SPM", top: 880)
        + row("Magazingröße", "30", top: 940)
        + row("Nachladezeit", "2,17 s", top: 1000)
        + row("Optimale Reichweite", "32 m", top: 1060)

    /// The values both pages show.
    static let expected: [InputField: Double] = [
        .weaponDamage: 97950, .critChance: 30, .critDamage: 80, .headshotDamage: 110, .damageToArmor: 8,
        .damageToHealth: 5, .damageToTargetOutOfCover: 10, .rpm: 650, .magazineSize: 30, .reloadSeconds: 2.17,
    ]
}

private extension StatsScan {
    func detection(_ field: InputField) -> Detection? {
        detections.first { $0.field == field }
    }

    /// The values of confident detections.
    var confidentValues: [InputField: Double] {
        var values: [InputField: Double] = [:]
        for detection in detections where detection.isConfident {
            values[detection.field] = detection.values.first
        }
        return values
    }
}

@Suite("Stats scan parser")
struct StatsTextParserTests {
    @Test func readsEveryFieldOfAnEnglishStatsPage() {
        let scan = StatsTextParser.parse(Page.english)
        #expect(scan.confidentValues == Page.expected)
        #expect(scan.detections.allSatisfy { $0.isConfident && $0.values.count == 1 })
        #expect(scan.undetectedFields.isEmpty)
        #expect(scan.detections.map(\.field) == StatsTextParser.fields)
    }

    @Test func readsADigitInsideAWordAsALetter() {
        let lines = [
            Page.line("Headsh0t Damage", left: 60, top: 100, width: 400),
            Page.line("110.0%", left: 900, top: 100, width: 200),
        ]
        #expect(StatsTextParser.parse(lines).confidentValues == [.headshotDamage: 110])
    }

    @Test func readsEveryFieldOfAGermanStatsPage() {
        let scan = StatsTextParser.parse(Page.german)
        #expect(scan.confidentValues == Page.expected)
        #expect(scan.undetectedFields.isEmpty)
    }

    @Test func pairsLabelAndValueOnOneLineWithoutPositions() {
        let lines = [
            "Weapon Damage 97,950", "CRITICAL HIT CHANCE 30.0%", "Critical Hit Damage80,0 %", "headshot damage: 110.0 %",
            "Damage to armor 8.0%", "DAMAGE TO HEALTH 5%", "Damage to Target Out Of Cover 10.0%",
            "Rate of Fire 650 RPM", "Mag Size 30", "Reload Time 2.17s",
        ].map { RecognizedLine($0) }
        let scan = StatsTextParser.parse(lines)
        #expect(scan.confidentValues == Page.expected)
    }

    @Test func toleratesOCRNoise() {
        let lines = [
            "Crltical Hit Chance 30.0%", "Kr1t. Trefferschaden 80,0 %", "Kopfschußschaden 110,0 %", "Damage to Armor 8.O%",
            "Schaden an Rustung 8,0 %", "Magazin 3O", "Headsh0t", "§§ ##", "MK17", "P416", "SR-1", "Police M4 Classic", "",
        ].map { RecognizedLine($0) }
        let scan = StatsTextParser.parse(lines)
        #expect(scan.detection(.critChance) == .init(field: .critChance, values: [30], issue: .partlyReadableLabel))
        #expect(scan.confidentValues == [.critDamage: 80, .headshotDamage: 110, .damageToArmor: 8, .magazineSize: 30])
        #expect(scan.detections.count == 5, "garbage and gun names propose nothing")
    }

    @Test func pairsAValueBelowItsLabel() {
        let lines = [
            Page.line("KRIT. TREFFERCHANCE", left: 40, top: 100, width: 360, height: 30),
            Page.line("KRIT. TREFFERSCHADEN", left: 600, top: 100, width: 400, height: 30),
            Page.line("30,0 %", left: 40, top: 140, width: 120),
            Page.line("80,0 %", left: 600, top: 140, width: 120),
        ]
        let scan = StatsTextParser.parse(lines)
        #expect(scan.confidentValues == [.critChance: 30, .critDamage: 80])
    }

    @Test func aValueBelongsToTheNearestLabelOnItsRow() {
        let lines = [
            Page.line("Critical Hit Chance", left: 40, top: 100, width: 300, height: 30),
            Page.line("Damage to Armor", left: 600, top: 100, width: 250, height: 30),
            Page.line("8.0%", left: 900, top: 100, width: 80, height: 30),
        ]
        let scan = StatsTextParser.parse(lines)
        #expect(scan.confidentValues == [.damageToArmor: 8])
        #expect(scan.undetectedFields.contains(.critChance))
    }

    @Test func doesNotPairAValueFarFromItsLabel() {
        let lines = [
            Page.line("Critical Hit Chance", left: 40, top: 100, width: 300, height: 30),
            Page.line("30.0%", left: 40, top: 400, width: 100, height: 30),
        ]
        #expect(StatsTextParser.parse(lines).detections.isEmpty)
    }

    @Test func reportsSeveralValuesForOneField() {
        let lines = ["Critical Hit Chance 30.0%", "Critical Hit Chance 25.0%"].map { RecognizedLine($0) }
        let detection = StatsTextParser.parse(lines).detection(.critChance)
        #expect(detection == .init(field: .critChance, values: [30, 25], issue: .severalValues))
        #expect(detection?.isConfident == false)
    }

    @Test func reportsLabelsThatRanTogether() {
        let scan = StatsTextParser.parse([RecognizedLine("Damage to Armor Damage to Health 8.0%")])
        #expect(scan.detections == [
            .init(field: .damageToArmor, values: [8], issue: .unclearLabel),
            .init(field: .damageToHealth, values: [8], issue: .unclearLabel),
        ])
    }

    @Test func readsValueFirstLinesAndReportsALabelBetweenTwoNumbers() {
        #expect(StatsTextParser.parse([RecognizedLine("+6.0% Critical Hit Chance")]).confidentValues == [.critChance: 6])
        let scan = StatsTextParser.parse([RecognizedLine("1 Critical Hit Chance 30.0%")])
        #expect(scan.detection(.critChance) == .init(field: .critChance, values: [1, 30], issue: .severalValues))
    }

    @Test(arguments: [
        ("Weapon Damage 97,950", InputField.weaponDamage, 97950.0),
        ("Waffenschaden 97.950", .weaponDamage, 97950),
        ("Damage 1,234,567", .weaponDamage, 1_234_567),
        ("Magazine Size 1.000", .magazineSize, 1000),
        ("Magazin 1,000", .magazineSize, 1000),
        ("RPM 650.0", .rpm, 650),
        ("Critical Hit Damage 125,5 %", .critDamage, 125.5),
        ("Reload 2170 ms", .reloadSeconds, 2.17),
        ("Reload Speed (ms) 2,170", .reloadSeconds, 2.17),
        ("Reload Speed 2170", .reloadSeconds, 2.17),
        ("Reload Speed 2,170", .reloadSeconds, 2.17),
        ("Nachladezeit 2,17 Sek.", .reloadSeconds, 2.17),
        ("Reload Speed 0", .reloadSeconds, 0),
    ])
    func readsNumbersInEitherConvention(_ text: String, field: InputField, expected: Double) {
        #expect(StatsTextParser.parse([RecognizedLine(text)]).confidentValues == [field: expected])
    }

    @Test(arguments: [
        "Reload Speed +15%", "Rate of Fire +10%", "Weapon Damage +15.0%", "Magazine Size +20%", "Assault Rifle Damage 15.0%",
        "Total Weapon Damage 97,950", "Gesamtwaffenschaden 12,0 %", "Critical Hit Chance 2.17 s", "Weapon Damage 12",
        "Critical Hit Chance 130%", "Optimal Range 32 m",
    ])
    func ignoresBonusesAndOtherStats(_ text: String) {
        #expect(StatsTextParser.parse([RecognizedLine(text)]).detections.isEmpty)
    }

    @Test func aUnitCanNameTheField() {
        #expect(StatsTextParser.parse([RecognizedLine("650 RPM")]).confidentValues == [.rpm: 650])
    }

    @Test func offersTheLargestNumberAsWeaponDamageWithoutCheckingIt() {
        let lines = [
            Page.line("Police M4", left: 60, top: 100, width: 240, height: 50),
            Page.line("97,950", left: 60, top: 200, width: 420, height: 120),
        ] + Page.row("Critical Hit Chance", "30.0%", top: 400) + Page.row("RPM", "650", top: 460)
        let scan = StatsTextParser.parse(lines)
        #expect(scan.detection(.weaponDamage) == .init(field: .weaponDamage, values: [97950], issue: .largestNumber))
        #expect(scan.confidentValues == [.critChance: 30, .rpm: 650])
    }

    @Test func offersEquallyLargeNumbersAsSeveralValues() {
        let lines = [
            Page.line("97,950", left: 60, top: 200, width: 420, height: 120),
            Page.line("88,000", left: 600, top: 200, width: 420, height: 120),
        ] + Page.row("Critical Hit Chance", "30.0%", top: 400) + Page.row("RPM", "650", top: 460)
        let detection = StatsTextParser.parse(lines).detection(.weaponDamage)
        #expect(detection == .init(field: .weaponDamage, values: [97950, 88000], issue: .severalValues))
    }

    @Test func aLabeledWeaponDamageWinsOverTheLargestNumber() {
        let lines = [
            Page.line("Weapon Damage 90,000", left: 60, top: 100, width: 400),
            Page.line("97,950", left: 60, top: 200, width: 420, height: 120),
            Page.line("Critical Hit Chance 30.0%", left: 60, top: 400, width: 400),
        ]
        #expect(StatsTextParser.parse(lines).detection(.weaponDamage) == .init(field: .weaponDamage, values: [90000], issue: nil))
    }

    @Test func splitsABlockOfLinesIntoEvenSlices() {
        let lines = RecognizedLine.lines(in: "Critical Hit Chance\n\nCritical Hit Damage\n",
                                         box: CGRect(x: 10, y: 100, width: 300, height: 120))
        #expect(lines == [
            RecognizedLine("Critical Hit Chance", box: CGRect(x: 10, y: 100, width: 300, height: 30)),
            RecognizedLine("Critical Hit Damage", box: CGRect(x: 10, y: 160, width: 300, height: 30)),
        ])
        #expect(RecognizedLine.lines(in: "RPM 650", box: nil) == [RecognizedLine("RPM 650")])
    }

    @Test func theScreenTourSampleShowsEveryKindOfRow() {
        let scan = StatsTextParser.parse(StatsScanSample.lines)
        #expect(scan.confidentValues == [
            .weaponDamage: 97950, .critChance: 30, .critDamage: 80, .damageToArmor: 8, .damageToHealth: 5,
            .magazineSize: 30, .reloadSeconds: 2.17,
        ])
        #expect(scan.detection(.headshotDamage)?.issue == .partlyReadableLabel)
        #expect(scan.detection(.rpm) == .init(field: .rpm, values: [650, 700], issue: .severalValues))
        #expect(scan.undetectedFields == [.damageToTargetOutOfCover])
    }
}

@Suite("Stat labels")
struct StatLabelTests {
    @Test(arguments: [
        ("Critical Hit Chance", InputField.critChance), ("Kritische Trefferchance", .critChance),
        ("Chance auf kritische Treffer", .critChance), ("Critical Hit Damage", .critDamage),
        ("Kritischer Trefferschaden", .critDamage), ("Headshot Damage", .headshotDamage),
        ("Kopfschuss-Schaden", .headshotDamage), ("Damage to Armor", .damageToArmor),
        ("Rüstungsschaden", .damageToArmor), ("Damage to Health", .damageToHealth),
        ("Gesundheitsschaden", .damageToHealth), ("Damage to Target out of Cover", .damageToTargetOutOfCover),
        ("Schaden an Zielen außer Deckung", .damageToTargetOutOfCover), ("Rate of Fire", .rpm),
        ("Schuss pro Minute", .rpm), ("Magazine", .magazineSize), ("Reload Time", .reloadSeconds),
        ("Nachladen", .reloadSeconds), ("Weapon Damage", .weaponDamage), ("Damage", .weaponDamage),
    ])
    func namesTheField(_ text: String, field: InputField) {
        #expect(StatLabel(text) == .field(field, isExact: true))
    }

    @Test(arguments: ["Total Weapon Damage", "Gesamtwaffenschaden", "Skill Damage", "Accuracy", "Stabilität", "ACR", ""])
    func leavesOtherStatsAlone(_ text: String) {
        #expect(StatLabel(text) == .other)
    }

    @Test func aMisreadLetterInALongWordIsNotExact() {
        #expect(StatLabel("Kopfschuszschaden") == .field(.headshotDamage, isExact: false))
        #expect(StatLabel("Crit Hit Chanse") == .other, "short words must be exact")
    }

    @Test func findsTheFewestEditsToAnyPartOfTheText() {
        func edits(_ word: String, _ text: String) -> Int {
            StatLabel.edits(toFind: Array(word.utf8), in: Array(text.utf8))
        }
        #expect(edits("armor", "damagetoarmor") == 0)
        #expect(edits("critical", "crlticalhitchance") == 1)
        #expect(edits("deckung", "") == 7)
    }
}
