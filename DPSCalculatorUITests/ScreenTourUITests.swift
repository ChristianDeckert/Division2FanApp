import XCTest

/// Walks through every screen and keeps a screenshot of each, so layout and readability can be
/// reviewed without tapping through the app by hand.
final class ScreenTourUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testTourInEnglish() throws {
        let app = launch(language: "en", locale: "en_US")
        tour(app)
    }

    @MainActor
    func testTourInGerman() throws {
        let app = launch(language: "de", locale: "de_DE")
        tour(app)
    }

    @MainActor
    func testCalculatorAtLargestTextSize() throws {
        let app = launch(language: "en", locale: "en_US",
                         extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        capture(app, "xxxl-1-top")
        app.swipeUp()
        capture(app, "xxxl-2-scrolled")

        let scanButton = app.buttons["scanStats"]
        for _ in 0..<12 where !scanButton.isHittable {
            app.swipeUp()
        }
        scanButton.tap()
        XCTAssertTrue(app.buttons["applyScan"].waitForExistence(timeout: 5))
        capture(app, "xxxl-3-scan-review")
        app.swipeUp()
        capture(app, "xxxl-4-scan-review-scrolled")
        app.buttons["cancelScan"].tap()
    }

    @MainActor
    private func launch(language: String, locale: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchReveal", "-AppleLanguages", "(\(language))", "-AppleLocale", locale,
                               "-scanStatsSample"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func tour(_ app: XCUIApplication) {
        let prefix = app.launchArguments[2].trimmingCharacters(in: CharacterSet(charactersIn: "()"))
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        resetIfPossible(app)
        capture(app, "\(prefix)-01-calculator")
        tourBuilds(app, prefix: prefix)
        tourTimeline(app, prefix: prefix)

        app.swipeUp()
        capture(app, "\(prefix)-02-inputs")

        let firstField = app.textFields.firstMatch
        if firstField.waitForExistence(timeout: 3) {
            firstField.tap()
            capture(app, "\(prefix)-03-editing")
            app.swipeDown()
        }

        pickGun(app, prefix: prefix)
        tourScan(app, prefix: prefix)

        app.swipeUp()
        app.swipeUp()
        capture(app, "\(prefix)-04-inputs-bottom")

        app.navigationBars.buttons.element(boundBy: 1).tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-05-modifiers")
        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("Glass")
        let glassCannon = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Glass Cannon'")).firstMatch
        XCTAssertTrue(glassCannon.waitForExistence(timeout: 5))
        // SwiftUI toggles in a List only flip when the switch itself is hit, not the label.
        glassCannon.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        capture(app, "\(prefix)-06-modifier-active")
        replaceGlassCannonWithSpotter(app, search: search, prefix: prefix)

        let closeLabels = NSPredicate(format: "label ==[c] %@ OR label ==[c] %@ OR label == %@", "close", "cancel", "Schließen")
        let closeSearch = app.buttons.matching(closeLabels).firstMatch
        if closeSearch.exists { closeSearch.tap() }
        app.swipeUp()
        capture(app, "\(prefix)-07-modifiers-list")

        let done = app.buttons.matching(NSPredicate(format: "label IN %@", ["Done", "Fertig"])).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        app.swipeDown()
        app.swipeDown()
        app.swipeDown()
        capture(app, "\(prefix)-08-calculator-with-modifier")

        app.tabBars.buttons.element(boundBy: 1).tap()
        sleep(8)
        capture(app, "\(prefix)-09-map")

        app.tabBars.buttons.element(boundBy: 2).tap()
        capture(app, "\(prefix)-10-intel")
        app.swipeUp()
        capture(app, "\(prefix)-11-intel-sources")
    }

    @MainActor
    private func pickGun(_ app: XCUIApplication, prefix: String) {
        let gunLabels = NSPredicate(format: "label BEGINSWITH 'Gun' OR label BEGINSWITH 'Waffenmodell'")
        let gunRow = app.buttons.matching(gunLabels).firstMatch
        XCTAssertTrue(gunRow.waitForExistence(timeout: 5))
        gunRow.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-03a-gun-picker")
        search.tap()
        search.typeText("Eagle")
        let eagleBearer = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Eagle Bearer'")).firstMatch
        XCTAssertTrue(eagleBearer.waitForExistence(timeout: 5))
        eagleBearer.tap()
        let pickedRow = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Eagle Bearer'")).firstMatch
        XCTAssertTrue(pickedRow.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-03b-gun-picked")
    }

    /// The scan sheet with the sample scan the app shows for `-scanStatsSample`. Cancel must
    /// leave the inputs as they were.
    @MainActor
    private func tourScan(_ app: XCUIApplication, prefix: String) {
        let scanButton = app.buttons["scanStats"]
        XCTAssertTrue(scanButton.waitForExistence(timeout: 5))
        if !scanButton.isHittable { app.swipeDown() }
        scanButton.tap()
        let apply = app.buttons["applyScan"]
        XCTAssertTrue(apply.waitForExistence(timeout: 5))
        XCTAssertTrue(apply.isEnabled, "confident values start checked")
        capture(app, "\(prefix)-03c-scan-review")

        let secondRate = app.buttons["scanChoice-rpm-1"]
        XCTAssertTrue(secondRate.waitForExistence(timeout: 5))
        secondRate.tap()
        let headshot = app.descendants(matching: .any)["scanRow-headshotDamage"]
        for _ in 0..<4 where !(headshot.exists && headshot.isHittable) {
            app.swipeUp()
        }
        headshot.tap()
        app.swipeUp()
        capture(app, "\(prefix)-03d-scan-review-bottom")

        app.buttons["cancelScan"].tap()
        XCTAssertTrue(apply.waitForNonExistence(timeout: 5))
        // The first input field is weapon damage; the sample scan read 97,950.
        let weaponDamage = app.textFields.firstMatch
        XCTAssertTrue(weaponDamage.waitForExistence(timeout: 5))
        XCTAssertNotEqual(weaponDamage.value as? String, "97950", "cancel applies nothing")
    }

    /// A djtickle link with one build: a talent that maps and a field that doesn't.
    private static let djtickleLink = "https://djtickle.com/calculator#b=" + Data("""
    {"hs":0,"ac":100,"b":{"A":{"B":"Tour","a":"ar","d":"ACR","e":80000,"f":30,"g":80,"h":110,"D":6,"H":21,\
    "i":1.91,"j":30,"k":650,"q":"Glass Cannon","R":10}}}
    """.utf8).base64EncodedString()

    /// A share link as the app writes it, base64url without padding.
    private static let shareLink: String = {
        let json = """
        {"version":1,"build":{"name":"Linked","selections":[{"modifierID":"vigilance","variantID":"normal","stacks":1}],\
        "options":{"overdrive":"none","totalWeaponDamageIsSeparateMultiplier":true},"input":{"weaponClass":"rifle",\
        "weaponDamage":150000,"rpm":320,"magazineSize":20,"reloadSeconds":2.45,"critChance":20,"critDamage":90,\
        "headshotDamage":80,"damageToArmor":0,"damageToHealth":0,"damageToTargetOutOfCover":0,\
        "weaponDamageBonusOnCard":0,"totalWeaponDamage":0,"amplifiedDamage":0,"accuracy":100,"headshotRate":20,\
        "armorShare":60,"outOfCoverShare":70}}}
        """
        let base64URL = Data(json.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        return "dpscalculator://build?d=\(base64URL)"
    }()

    @MainActor
    private func tourBuilds(_ app: XCUIApplication, prefix: String) {
        let chipA = app.buttons["buildChip-A"]
        XCTAssertTrue(chipA.waitForExistence(timeout: 5))
        app.buttons["buildChip-B"].tap()
        capture(app, "\(prefix)-01a-build-b")
        chipA.tap()

        app.buttons["compareBuilds"].tap()
        let compareRow = app.buttons["compareRow-A"]
        XCTAssertTrue(compareRow.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-01b-compare")
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Done", "Fertig"])).firstMatch.tap()
        XCTAssertTrue(compareRow.waitForNonExistence(timeout: 5))

        app.buttons["buildActions"].tap()
        let importItem = app.buttons.matching(
            NSPredicate(format: "identifier == 'importBuild' OR label IN %@", ["Import build", "Build importieren"])
        ).firstMatch
        XCTAssertTrue(importItem.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-01c-build-menu")
        importItem.tap()

        let linkField = app.descendants(matching: .any).matching(identifier: "importLink").firstMatch
        XCTAssertTrue(linkField.waitForExistence(timeout: 5))
        linkField.tap()
        linkField.typeText(Self.djtickleLink)
        let confirm = app.buttons["confirmImport"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: confirm)
        waitForExpectations(timeout: 5)
        capture(app, "\(prefix)-01d-import")
        app.swipeUp()
        capture(app, "\(prefix)-01e-import-notes")
        app.buttons["cancelImport"].tap()
        XCTAssertTrue(linkField.waitForNonExistence(timeout: 5))

        guard let shareURL = URL(string: Self.shareLink) else { return XCTFail("share link is not a URL") }
        app.open(shareURL)
        XCTAssertTrue(confirm.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Linked"].waitForExistence(timeout: 5))
        capture(app, "\(prefix)-01f-opened-link")
        app.buttons["cancelImport"].tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func tourTimeline(_ app: XCUIApplication, prefix: String) {
        let header = app.buttons["dpsOverTime"]
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        if !header.isHittable { app.swipeUp() }
        header.tap()
        let chart = app.descendants(matching: .any)["dpsOverTimeChart"]
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        // A short drag along the right edge, beside the chart, so it neither selects nor overshoots.
        let lower = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.8))
        let upper = app.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.62))
        lower.press(forDuration: 0.05, thenDragTo: upper)
        capture(app, "\(prefix)-01g-dps-over-time")
        upper.press(forDuration: 0.05, thenDragTo: lower)
        // The header button's frame spans the whole expanded panel; tap its title row.
        header.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 38)).tap()
        XCTAssertTrue(chart.waitForNonExistence(timeout: 5))
        app.swipeDown()
    }

    /// Spotter is a chest talent like Glass Cannon, so switching it on replaces Glass Cannon.
    @MainActor
    private func replaceGlassCannonWithSpotter(_ app: XCUIApplication, search: XCUIElement, prefix: String) {
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Glass".count) + "Spotter")
        let spotter = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Spotter'")).firstMatch
        XCTAssertTrue(spotter.waitForExistence(timeout: 5))
        spotter.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let notice = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Glass Cannon'")).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: 5))
        capture(app, "\(prefix)-06b-slot-replaced")
        // The banner's button comes before the search field's close button, which shares the German label.
        app.buttons.matching(NSPredicate(format: "label IN %@", ["Dismiss", "Schließen"])).firstMatch.tap()
        XCTAssertTrue(notice.waitForNonExistence(timeout: 5))
    }

    @MainActor
    private func resetIfPossible(_ app: XCUIApplication) {
        let reset = app.navigationBars.buttons.element(boundBy: 0)
        guard reset.exists else { return }
        reset.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label IN %@", ["Reset", "Zurücksetzen"])).firstMatch
        if confirm.waitForExistence(timeout: 3) { confirm.tap() }
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
