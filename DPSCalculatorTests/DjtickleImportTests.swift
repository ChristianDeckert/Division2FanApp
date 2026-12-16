import Compression
import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("djtickle links")
struct DjtickleImportTests {
    let catalog: ModifierCatalog
    let importer: BuildImporter

    init() throws {
        catalog = try ModifierCatalog.bundled()
        importer = BuildImporter(catalog: catalog, weapons: try WeaponCatalog.bundled())
    }

    private func base64Link(_ json: String) -> String {
        "https://djtickle.com/calculator#b=" + Data(json.utf8).base64EncodedString()
    }

    private func deflatedLink(_ json: String) throws -> String {
        "https://djtickle.com/calculator#z=" + Base64URL.encode(try Self.deflate(Data(json.utf8)))
    }

    /// Raw DEFLATE with the same algorithm the app inflates with.
    private static func deflate(_ data: Data) throws -> Data {
        var output = Data(count: data.count + 1024)
        let capacity = output.count
        let written = output.withUnsafeMutableBytes { destination in
            data.withUnsafeBytes { source in
                compression_encode_buffer(
                    destination.baseAddress!.assumingMemoryBound(to: UInt8.self), capacity,
                    source.baseAddress!.assumingMemoryBound(to: UInt8.self), data.count,
                    nil, COMPRESSION_ZLIB
                )
            }
        }
        try #require(written > 0)
        return output.prefix(written)
    }

    private func only(_ link: String) throws -> ImportCandidate {
        let parsed = try importer.parse(link)
        #expect(parsed.source == .djtickle)
        try #require(parsed.candidates.count == 1)
        return parsed.candidates[0]
    }

    // MARK: - Full mapping

    /// Every packed key, values as strings the way djtickle's form fields hold them.
    private static let fullBuild = """
    {"m":"single","t":"calc","hs":25,"ac":90,"b":{"A":{
    "a":"ar","d":"ACR","b":"","c":"","B":"Striker AR",
    "e":"80000","f":"30","g":"80","h":"110","D":"6","H":"21","i":"1.91","j":"30","k":"650",
    "o":"0","l":true,"n":"10","Z":"5","C":false,
    "p":"Striker's Battlegear (4 pieces)","P":true,"Q":false,
    "q":"Glass Cannon","r":false,"s":"Vigilance","u":true,
    "v":"Optimist","w":"true","V":"Killer","W":false,
    "x":"Coyote's Mask","y":"15-25","E":true,"F":"3","K":"redline","L":"40","B3":"85",
    "O":"15","R":"10","S":"5","T":"10","U":"20","X":"4","A1":"0","A2":"","A3":0,"zz":"mystery"}}}
    """

    @Test func mapsEveryFieldTheModelSupports() throws {
        let candidate = try only(base64Link(Self.fullBuild))
        let build = candidate.build
        #expect(candidate.id == "A")
        #expect(build.name == "Striker AR")

        let expected = DamageInput(
            weaponClass: .assaultRifle, weaponName: "ACR", weaponDamage: 80000, rpm: 650, magazineSize: 30,
            reloadSeconds: 1.91,
            critChance: 35, critDamage: 90, headshotDamage: 130, // stat + extra: 30 + 5, 80 + 10, 110 + 20
            damageToArmor: 10, damageToHealth: 21, // 6 + 4 extra
            damageToTargetOutOfCover: 15, // gun attribute 10 + extra 5
            totalWeaponDamage: 15, accuracy: 85, headshotRate: 40 // the build's own values win over hs/ac
        )
        #expect(build.input == expected)
        #expect(build.options == ModelOptions(overdrive: .redline))

        #expect(build.selections == [
            ModifierSelection(modifierID: "optimist", variantID: "perfect", stacks: 5),
            ModifierSelection(modifierID: "strikers-gamble", variantID: "chest", stacks: 200),
            ModifierSelection(modifierID: "coyotes-mask-mid", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "vigilance", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "echo", variantID: "normal", stacks: 30),
            ModifierSelection(modifierID: "paradox", variantID: "normal", stacks: 6), // 3 % in 0.5 % steps
        ])
        #expect(candidate.notes == [
            .variantUnavailable(modifierName: "Vigilance", .perfect),
            .notImported(.djtickle(.extraRateOfFire), value: "10"),
            .targetOutOfCover(false),
            .notImported(.unknownKey("zz"), value: "mystery"),
            .switchedOff(modifierName: "Killer", slot: .weaponTalent),
            .switchedOff(modifierName: "Glass Cannon", slot: .chest),
        ])
    }

    @Test func deflatedLinkReadsTheSameAsTheBase64One() throws {
        let plain = try importer.parse(base64Link(Self.fullBuild)).candidates
        let deflated = try importer.parse(try deflatedLink(Self.fullBuild)).candidates
        #expect(deflated == plain)
    }

    /// Made with Python's zlib (wbits −15), so the fixture does not depend on Apple's encoder.
    /// Payload: two builds, A a Lady Death SMG, B a Classic M1A, with hs 10 and ac 80.
    private static let pythonDeflatedLink = "https://djtickle.com/calculator#z="
        + "XY7LDoIwEEV_hcyakBYFoTuUhQv9iMobIRLKxpD-u3dISdQuOmemNz2z0kiKitc46bkinxZ05WRArSElhU-6IJWgPkitlPF1Ruam"
        + "y7eXV3ppEdUYmLGhLfT7VGEQCxxwDT5GgAZw4kkLiBhyjqFeUbnvUGWQhsAeeGB4AlJ8ZH3eYN2sc1cPvHYJvgzamK7w7jJzYhl9"
        + "mUPhzOluTnaz-DOHQezEUjixRNha-wE"

    @Test func readsAKnownGoodDeflatedLinkWithSeveralBuilds() throws {
        let parsed = try importer.parse(Self.pythonDeflatedLink)
        #expect(parsed.candidates.map(\.id) == ["A", "B"])

        let ladyDeath = parsed.candidates[0].build
        #expect(ladyDeath.name == "Lady Death")
        #expect(ladyDeath.input.weaponClass == .submachineGun)
        #expect(ladyDeath.input.weaponName == "Lady Death")
        #expect(ladyDeath.input.critChance == 45)
        #expect(ladyDeath.input.headshotRate == 10)
        #expect(ladyDeath.input.accuracy == 80)
        #expect(ladyDeath.selections.map(\.modifierID) == ["lady-death"], "the exotic gun brings its talent")
        #expect(parsed.candidates[0].notes.isEmpty)

        let rifle = parsed.candidates[1].build
        #expect(rifle.name == nil)
        #expect(rifle.input.weaponClass == .rifle)
        #expect(rifle.input.weaponName == "Classic M1A")
        #expect(rifle.input.weaponDamage == 150000)
        #expect(rifle.selections.isEmpty)
    }

    /// Validation scenario S1 (Docs/Validation.md), entered with JSON numbers. Health in cover:
    /// hit = 80,000 × 1.21 = 96,800; average = 96,800 × (1 + 0.3 × 0.8) = 120,032;
    /// sustained = 30 × 120,032 / (30 × 60 / 650 + 1.91) = 769,562.4; djtickle shows 769,562.
    @Test func importedScenarioS1MatchesDjtickle() throws {
        let link = base64Link("""
        {"hs":0,"ac":100,"b":{"A":{"a":"ar","d":"ACR","e":80000,"f":30,"g":80,"h":110,"D":6,"H":21,
        "i":1.91,"j":30,"k":650,"Z":10,"K":"none","C":false}}}
        """)
        let build = try only(link).build
        let modifiers = catalog.resolve(build.selections).active
        let result = try DamageEngine.evaluate(build.input, modifiers: modifiers, options: build.options)[.healthInCover]
        #expect(abs(result.body - 96_800) < 1e-6)
        #expect(abs(result.averageHit - 120_032) < 1e-6)
        #expect(abs(result.sustainedDPS - 769_562.4) < 0.1)
    }

    // MARK: - What does not map

    @Test func missingStatsAreListedWithTheValueUsed() throws {
        let candidate = try only(base64Link(#"{"b":{"A":{"a":"lmg","e":"70000","f":"","h":null}}}"#))
        let input = candidate.build.input
        #expect(input.rpm == WeaponClass.lightMachineGun.profile.rpm)
        #expect(input.critDamage == 25)
        #expect(candidate.notes == [
            .missingStat(.rpm, value: 700), .missingStat(.magazineSize, value: 100),
            .missingStat(.reloadSeconds, value: 3.85), .missingStat(.critChance, value: 0),
            .missingStat(.critDamage, value: 25), .missingStat(.headshotDamage, value: 0),
            .missingStat(.damageToArmor, value: 0), .missingStat(.damageToHealth, value: 0),
            .missingStat(.headshotRate, value: 0), .missingStat(.accuracy, value: 100),
        ])
    }

    @Test func unknownNamesAndValuesAreListed() throws {
        let link = base64Link("""
        {"hs":"lots","ac":100,"b":{"A":{"a":"crossbow","d":"Not A Gun","e":"5000x","f":30,"g":80,"h":0,"D":0,"H":0,
        "i":2,"j":30,"k":600,"q":"Unknown Talent","x":"Ninjabike Messenger Bag","p":"Striker's Battlegear (2 pieces)",
        "K":"tech","y":"15-25","E":"7","L":50}}}
        """)
        let candidate = try only(link)
        #expect(candidate.build.input.weaponClass == .assaultRifle)
        #expect(candidate.build.input.weaponDamage == 0)
        #expect(candidate.build.selections.isEmpty)
        #expect(candidate.build.options.overdrive == OverdriveEvent.none)
        #expect(candidate.notes == [
            .notImported(.djtickle(.weaponClass), value: "crossbow"),
            .missingWeaponClass,
            .notImported(.djtickle(.standardGun), value: "Not A Gun"),
            .notImported(.djtickle(.weaponDamage), value: "5000x"),
            .notImported(.djtickle(.overdrive), value: "tech"),
            .notImported(.djtickle(.gearSet), value: "Striker's Battlegear (2 pieces)"),
            .notImported(.djtickle(.exoticGear), value: "Ninjabike Messenger Bag"),
            .notImported(.djtickle(.chestTalent), value: "Unknown Talent"),
            .notImported(.djtickle(.echo), value: "7"),
            .notImported(.djtickle(.headshotRate), value: "lots"),
        ])
    }

    @Test func namesMatchDespiteSpellingAndPerfectPrefix() throws {
        let link = base64Link("""
        {"hs":0,"ac":100,"b":{"A":{"a":"shotgun","e":1,"f":0,"g":25,"h":0,"D":0,"H":0,"i":3,"j":7,"k":160,
        "v":"Perfect close and personal","p":"STRIKERS BATTLEGEAR","Q":"1","P":"1","x":"Memento"}}}
        """)
        let candidate = try only(link)
        #expect(candidate.build.selections == [
            ModifierSelection(modifierID: "close-and-personal", variantID: "perfect", stacks: 1),
            ModifierSelection(modifierID: "strikers-gamble", variantID: "both", stacks: 200),
        ])
        #expect(candidate.notes == [
            .switchedOff(modifierName: "Memento (trophies)", slot: .backpack),
            .switchedOff(modifierName: "Memento (short-term)", slot: .backpack),
        ])
    }

    @Test func setPiecesTheCatalogLacksAreListed() throws {
        let link = base64Link("""
        {"hs":0,"ac":100,"b":{"A":{"a":"ar","e":1,"f":0,"g":25,"h":0,"D":0,"H":0,"i":2,"j":30,"k":600,
        "p":"Hunter's Fury (4 pieces)","P":true,"Q":true,"x":"Coyote's Mask","y":"somewhere"}}}
        """)
        let candidate = try only(link)
        #expect(candidate.build.selections == [ModifierSelection(modifierID: "hunters-fury", variantID: "four", stacks: 5)])
        #expect(candidate.notes == [
            .variantUnavailable(modifierName: "Hunter's Fury", .gearSetChest),
            .variantUnavailable(modifierName: "Hunter's Fury", .gearSetBackpack),
            .notImported(.djtickle(.coyoteRange), value: "somewhere"),
            .notImported(.djtickle(.exoticGear), value: "Coyote's Mask"),
        ])
    }

    @Test func exoticGunTalentWinsTheWeaponTalentSlot() throws {
        let link = base64Link("""
        {"hs":0,"ac":100,"b":{"A":{"a":"ar","b":"Strega","d":"ACR","e":1,"f":0,"g":25,"h":0,"D":0,"H":0,
        "i":2,"j":30,"k":600,"v":"Optimist","y":"25 m+","x":"coyotes mask"}}}
        """)
        let candidate = try only(link)
        #expect(candidate.build.input.weaponName == "Strega")
        #expect(candidate.build.selections.map(\.modifierID) == ["strega", "coyotes-mask-far"])
        #expect(candidate.notes == [
            .notImported(.djtickle(.standardGun), value: "ACR"),
            .switchedOff(modifierName: "Optimist", slot: .weaponTalent),
        ])
    }

    @Test func exoticGunWithoutCatalogTalentIsImportedAndListed() throws {
        let link = base64Link("""
        {"hs":0,"ac":100,"b":{"A":{"a":"ar","b":"Eagle Bearer","e":1,"f":0,"g":25,"h":0,"D":0,"H":0,
        "i":2.34,"j":30,"k":850}}}
        """)
        let candidate = try only(link)
        #expect(candidate.build.input.weaponName == "Eagle Bearer")
        #expect(candidate.build.selections.isEmpty)
        #expect(candidate.notes == [.exoticTalentUnavailable(gunName: "Eagle Bearer")])
        #expect(candidate.notes.allSatisfy { $0.isNotImported }, "listed under Not imported")
    }

    @Test func pageWideUnknownKeysAreListedForEveryBuild() throws {
        let link = base64Link(#"{"hs":0,"ac":100,"v":2,"b":{"A":{"a":"ar","e":1},"B":{"a":"ar","e":2}}}"#)
        let candidates = try importer.parse(link).candidates
        #expect(candidates.allSatisfy { $0.notes.contains(.notImported(.unknownKey("v"), value: "2")) })
    }

    // MARK: - Broken links

    nonisolated private static func base64Fragment(_ json: String) -> String {
        "https://djtickle.com/calculator#b=" + Data(json.utf8).base64EncodedString()
    }

    nonisolated private static let brokenLinks: [(link: String, error: BuildImportError)] = [
        ("https://djtickle.com/calculator#b=!!!", .unreadableData),
        ("https://djtickle.com/calculator#z=bm90IGRlZmxhdGVk", .unreadableData),
        (base64Fragment("not json"), .unreadableData),
        (base64Fragment("[1,2]"), .unreadableData),
        (base64Fragment(#"{"b":[1]}"#), .unreadableData),
        (base64Fragment(#"{"b":{"A":1}}"#), .unreadableData),
        (base64Fragment(#"{"hs":10}"#), .noBuilds),
        (base64Fragment(#"{"b":{}}"#), .noBuilds),
        ("https://djtickle.com/calculator#x=abc", .notALink),
    ]

    @Test(arguments: brokenLinks)
    func brokenLinksAreReported(link: String, error: BuildImportError) {
        #expect(throws: error) {
            try importer.parse(link)
        }
    }
}
