import DamageEngine
import Foundation
import Testing
@testable import DPSCalculator

@Suite("Share links")
struct BuildLinkTests {
    let importer: BuildImporter

    init() throws {
        importer = BuildImporter(catalog: try ModifierCatalog.bundled(), weapons: try WeaponCatalog.bundled())
    }

    private var sampleBuild: Build {
        var build = Build.example
        build.name = "Striker AR ⚡︎"
        build.input.weaponName = "Eagle Bearer"
        build.input.accuracy = 85
        build.selections = [
            ModifierSelection(modifierID: "strikers-gamble", variantID: "chest", stacks: 150),
            ModifierSelection(modifierID: "vigilance", variantID: "normal", stacks: 1),
        ]
        build.options = ModelOptions(overdrive: .redline, totalWeaponDamageIsSeparateMultiplier: false)
        return build
    }

    @Test func roundTripsABuild() throws {
        let url = try BuildLink.url(for: sampleBuild)
        #expect(url.scheme == "dpscalculator")
        #expect(url.host() == "build")
        let data = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
        #expect(data.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }, "base64url without padding")

        let parsed = try importer.parse(url.absoluteString)
        #expect(parsed.source == .shareLink)
        #expect(parsed.candidates.count == 1)
        #expect(parsed.candidates[0].build == sampleBuild)
        #expect(parsed.candidates[0].notes.isEmpty)
    }

    @Test func findsTheLinkInsideASharedMessage() throws {
        let url = try BuildLink.url(for: sampleBuild)
        let message = "Try my build!\n\(url.absoluteString)\nOpen this link on an iPhone with DPS Calculator."
        #expect(try importer.parse(message).candidates.first?.build == sampleBuild)
    }

    @Test func oddValuesSurviveTheLink() throws {
        var build = Build.example
        build.input.weaponDamage = .infinity
        let parsed = try importer.parse(try BuildLink.url(for: build).absoluteString)
        #expect(parsed.candidates[0].build.input.weaponDamage == .infinity)
    }

    @Test func modifiersAndGunsMissingHereAreListed() throws {
        var build = Build.example
        build.input.weaponName = "Prototype Gun"
        build.selections = [
            ModifierSelection(modifierID: "future-talent", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "glass-cannon", variantID: "normal", stacks: 1),
            ModifierSelection(modifierID: "spotter", variantID: "normal", stacks: 1),
        ]
        let candidate = try importer.parse(try BuildLink.url(for: build).absoluteString).candidates[0]
        #expect(candidate.build.selections.map(\.modifierID) == ["glass-cannon"])
        #expect(candidate.build.input.weaponName == nil)
        #expect(candidate.notes == [
            .notImported(.modifier, value: "future-talent"),
            .switchedOff(modifierName: "Spotter", slot: .chest),
            .notImported(.gun, value: "Prototype Gun"),
        ])
    }

    @Test func linksFromANewerAppVersionAreRefused() throws {
        let payload = Base64URL.encode(Data(#"{"version":2,"build":{"future":true}}"#.utf8))
        #expect(throws: BuildImportError.newerVersion) {
            try importer.parse("dpscalculator://build?d=\(payload)")
        }
    }

    @Test(arguments: [
        ("dpscalculator://build?d=%%%", BuildImportError.unreadableData),
        ("dpscalculator://build?d=bm90IGpzb24", BuildImportError.unreadableData),
        ("dpscalculator://build", BuildImportError.unreadableData),
        ("dpscalculator://settings?d=e30", BuildImportError.notALink),
        ("https://example.com/build", BuildImportError.notALink),
        ("just some text", BuildImportError.notALink),
    ])
    func unreadableLinksAreReported(link: String, error: BuildImportError) {
        #expect(throws: error) {
            try importer.parse(link)
        }
    }

    @Test func base64URLAcceptsBothAlphabetsWithAndWithoutPadding() {
        let data = Data([0xFB, 0xFF, 0xBF, 0x01])
        #expect(Base64URL.encode(data) == "-_-_AQ")
        #expect(Base64URL.decode("-_-_AQ") == data)
        #expect(Base64URL.decode("+/+/AQ==") == data)
        #expect(Base64URL.decode("%2B%2F%2B%2FAQ%3D%3D") == data)
        #expect(Base64URL.decode("A") == nil)
    }
}
