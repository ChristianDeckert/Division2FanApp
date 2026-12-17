import XCTest

/// Produces the App Store screenshots. Run on an iPhone 17 Pro simulator (6.3", 1206 × 2622)
/// with a clean status bar, then export the attachments (see Docs/AppStore/Metadata.md).
final class AppStoreScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testScreenshotsEnglish() throws {
        try screenshots(language: "en", locale: "en_US", labels: .english)
    }

    @MainActor
    func testScreenshotsGerman() throws {
        try screenshots(language: "de", locale: "de_DE", labels: .german)
    }

    private struct Labels {
        let reset: String
        let done: String
        let whyThisNumber: String
        let allTargets: String
        let calculator: String
        let intel: String
        let modifiers: String
        let weaponClass: String

        static let english = Labels(reset: "Reset", done: "Done", whyThisNumber: "Why this number",
                                    allTargets: "All targets", calculator: "Calculator", intel: "Intel",
                                    modifiers: "Modifiers", weaponClass: "Weapon class")
        static let german = Labels(reset: "Zurücksetzen", done: "Fertig", whyThisNumber: "Wie die Zahl entsteht",
                                   allTargets: "Alle Ziele", calculator: "Rechner", intel: "Intel",
                                   modifiers: "Modifikatoren", weaponClass: "Waffenklasse")
    }

    @MainActor
    private func screenshots(language: String, locale: String, labels: Labels) throws {
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchReveal", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons[labels.reset].firstMatch.tap()

        app.navigationBars.buttons.element(boundBy: 1).tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        let sheetBar = app.navigationBars[labels.modifiers]
        for _ in 0..<3 where sheetBar.frame.minY > app.frame.height * 0.2 {
            sheetBar.swipeUp()
            sleep(1)
        }
        enableModifier(named: "Glass Cannon", app: app, search: search)
        enableModifier(named: "Vigilance", app: app, search: search)
        closeSearch(app)
        for _ in 0..<3 where sheetBar.frame.minY > app.frame.height * 0.2 {
            sheetBar.swipeUp()
            sleep(1)
        }
        capture(app, language, "04-modifiers")
        app.buttons[labels.done].firstMatch.tap()

        capture(app, language, "01-calculator")

        let whyThisNumber = app.buttons[labels.whyThisNumber].firstMatch
        scroll(app, toTop: whyThisNumber)
        whyThisNumber.tap()
        let allTargets = app.buttons[labels.allTargets].firstMatch
        XCTAssertTrue(allTargets.waitForExistence(timeout: 3))
        if !allTargets.isHittable { scroll(app, toTop: allTargets, at: 0.5) }
        allTargets.tap()
        scroll(app, toTop: whyThisNumber)
        capture(app, language, "02-breakdown")

        scroll(app, toTop: app.buttons[labels.weaponClass].firstMatch, at: 0.2)
        capture(app, language, "03-inputs")

        for _ in 0..<4 { app.swipeUp() }
        capture(app, language, "05-scenario")

        app.tabBars.buttons[labels.intel].tap()
        app.swipeUp()
        app.swipeUp()
        capture(app, language, "06-sources")

        app.tabBars.buttons[labels.calculator].tap()
        captureDPSOverTime(app, language, labels)
    }

    /// Striker's Gamble builds its stacks hit by hit, so the chart shows the ramp up to sustained
    /// DPS as well as the reloads.
    @MainActor
    private func captureDPSOverTime(_ app: XCUIApplication, _ language: String, _ labels: Labels) {
        app.navigationBars.buttons.element(boundBy: 1).tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        enableModifier(named: "Striker", app: app, search: search)
        closeSearch(app)
        app.buttons[labels.done].firstMatch.tap()

        let header = app.buttons["dpsOverTime"]
        scroll(app, toTop: header, at: 0.3)
        header.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dpsOverTimeChart"].waitForExistence(timeout: 3))
        scroll(app, toTop: header)
        capture(app, language, "07-dps-over-time")
    }

    /// Drags slowly (no momentum) until `element` sits at `fraction` of the screen height, so the
    /// screenshots frame the same content on every screen size.
    @MainActor
    private func scroll(_ app: XCUIApplication, toTop element: XCUIElement, at fraction: CGFloat = 0.14) {
        let height = app.frame.height
        for _ in 0..<15 {
            let delta = element.frame.minY - height * fraction
            if abs(delta) < 24 { return }
            let distance = min(abs(delta), height * 0.4) / height
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: delta > 0 ? 0.65 : 0.25))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: delta > 0 ? 0.65 - distance : 0.25 + distance))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
    }

    @MainActor
    private func enableModifier(named name: String, app: XCUIApplication, search: XCUIElement) {
        search.tap()
        // An empty search field reports its placeholder as its value.
        let current = (search.value as? String) ?? ""
        let typed = current == (search.placeholderValue ?? "") ? 0 : current.count
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: typed) + name)
        let row = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        // Tap the switch control itself: XCUITest scrolls it clear of the keyboard and search
        // field first, and a List row only flips when the control is hit, not the label.
        let control = row.switches.firstMatch
        if control.exists { control.tap() } else { row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
        let switchedOn = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: row)
        wait(for: [switchedOn], timeout: 3)
    }

    @MainActor
    private func closeSearch(_ app: XCUIApplication) {
        let closeLabels = NSPredicate(format: "label ==[c] %@ OR label ==[c] %@ OR label == %@", "close", "cancel", "Schließen")
        let close = app.buttons.matching(closeLabels).firstMatch
        if close.exists { close.tap() }
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ language: String, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "appstore-\(language)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
