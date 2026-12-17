import Foundation
import Testing
@testable import DamageEngine

/// TestFlight builds 11 and 12 saved `DamageInput` and `ModelOptions` with these keys.
@Suite("Data saved by builds 11 and 12")
struct SavedDataCompatibilityTests {
    @Test func inputWithoutAccuracyHitsEveryShot() throws {
        let json = """
        {"weaponClass":"assaultRifle","weaponDamage":5000,"rpm":650,"magazineSize":30,"reloadSeconds":2.17,
        "critChance":30,"critDamage":80,"headshotDamage":110,"damageToArmor":8,"damageToHealth":5,
        "damageToTargetOutOfCover":10,"weaponDamageBonusOnCard":0,"totalWeaponDamage":0,"amplifiedDamage":0,
        "headshotRate":0,"armorShare":60,"outOfCoverShare":70}
        """
        let input = try JSONDecoder().decode(DamageInput.self, from: Data(json.utf8))
        #expect(input.accuracy == 100)
        #expect(input.weaponName == nil)
        #expect(input == .example)
    }

    @Test func redlineSwitchBecomesAnOverdriveEvent() throws {
        let switchedOn = #"{"redlineOverdrive":true,"totalWeaponDamageIsSeparateMultiplier":false}"#
        let switchedOff = #"{"redlineOverdrive":false,"totalWeaponDamageIsSeparateMultiplier":true}"#
        let decoder = JSONDecoder()
        #expect(try decoder.decode(ModelOptions.self, from: Data(switchedOn.utf8))
            == ModelOptions(overdrive: .redline, totalWeaponDamageIsSeparateMultiplier: false))
        #expect(try decoder.decode(ModelOptions.self, from: Data(switchedOff.utf8))
            == ModelOptions(overdrive: .none, totalWeaponDamageIsSeparateMultiplier: true))
    }

    @Test func optionsWithoutAnyEventKeyAreRejected() {
        let json = #"{"totalWeaponDamageIsSeparateMultiplier":true}"#
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(ModelOptions.self, from: Data(json.utf8))
        }
    }

    @Test(arguments: OverdriveEvent.allCases)
    func currentFormatRoundTrips(_ event: OverdriveEvent) throws {
        let options = ModelOptions(overdrive: event, totalWeaponDamageIsSeparateMultiplier: false)
        let decodedOptions = try JSONDecoder().decode(ModelOptions.self, from: JSONEncoder().encode(options))
        #expect(decodedOptions == options)

        var input = DamageInput.example
        input.accuracy = 65
        input.weaponName = "Eagle Bearer"
        let decodedInput = try JSONDecoder().decode(DamageInput.self, from: JSONEncoder().encode(input))
        #expect(decodedInput == input)
    }
}
