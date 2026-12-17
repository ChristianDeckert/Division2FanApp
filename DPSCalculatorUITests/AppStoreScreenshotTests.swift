import XCTest

/// Produces the App Store screenshots. Run on an iPhone 17 Pro simulator (6.3", 1206 × 2622) and on
/// the iPhone Duo simulator, closed and open, with a clean status bar (see Docs/AppStore/Metadata.md).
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

    @MainActor
    func testDuoOpenEnglish() throws {
        try duoOpenScreenshots(language: "en", locale: "en_US", labels: .english)
    }

    @MainActor
    func testDuoOpenGerman() throws {
        try duoOpenScreenshots(language: "de", locale: "de_DE", labels: .german)
    }

    private struct Labels {
        let reset: String
        let done: String
        let whyThisNumber: String
        let allTargets: String
        let modifiers: String
        let weaponClass: String

        static let english = Labels(reset: "Reset", done: "Done", whyThisNumber: "Why this number",
                                    allTargets: "All targets", modifiers: "Modifiers",
                                    weaponClass: "Weapon class")
        static let german = Labels(reset: "Zurücksetzen", done: "Fertig", whyThisNumber: "Wie die Zahl entsteht",
                                   allTargets: "Alle Ziele", modifiers: "Modifikatoren",
                                   weaponClass: "Waffenklasse")
    }

    @MainActor
    private func screenshots(language: String, locale: String, labels: Labels) throws {
        let app = launch(language: language, locale: locale)
        resetBuild(app, labels)

        app.buttons["openModifiers"].tap()
        let search = app.revealedSearchField()
        XCTAssertTrue(search.exists)
        expandSheet(app, labels)
        enableModifier(named: "Glass Cannon", app: app, search: search)
        enableModifier(named: "Vigilance", app: app, search: search)
        closeSearch(app)
        expandSheet(app, labels)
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

        app.tab(2).tap()
        app.swipeUp()
        app.swipeUp()
        capture(app, language, "06-sources")

        app.tab(0).tap()
        captureDPSOverTime(app, language, labels)
    }

    /// Striker's Gamble builds its stacks hit by hit, so the chart shows the ramp up to sustained
    /// DPS as well as the reloads.
    @MainActor
    private func captureDPSOverTime(_ app: XCUIApplication, _ language: String, _ labels: Labels) {
        showDPSOverTime(app, labels)
        capture(app, language, "07-dps-over-time")
    }

    @MainActor
    private func showDPSOverTime(_ app: XCUIApplication, _ labels: Labels) {
        app.buttons["openModifiers"].tap()
        let search = app.revealedSearchField()
        XCTAssertTrue(search.exists)
        enableModifier(named: "Striker", app: app, search: search)
        closeSearch(app)
        app.buttons[labels.done].firstMatch.tap()

        let header = app.buttons["dpsOverTime"]
        scroll(app, toTop: header, at: 0.3)
        header.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dpsOverTimeChart"].waitForExistence(timeout: 3))
        scroll(app, toTop: header)
    }

    /// The open iPhone Duo in landscape: results and inputs side by side. XCTest screenshots of the
    /// inner display come out black, so each screen is announced in the log and
    /// Scripts/capture_duo_open.sh takes the picture with simctl.
    @MainActor
    private func duoOpenScreenshots(language: String, locale: String, labels: Labels) throws {
        let app = launch(language: language, locale: locale)
        // XCTest reports the app frame of the landscape inner display in portrait, so drags measured
        // against the app land in the wrong place. Measure against the results column instead.
        let results = app.scrollViews["resultsColumn"]
        try XCTSkipUnless(app.scrollViews["inputsColumn"].exists, "Needs the iPhone Duo open in landscape")

        resetBuild(app, labels)

        app.buttons["openModifiers"].tap()
        var search = app.revealedSearchField()
        XCTAssertTrue(search.exists)
        enableModifier(named: "Glass Cannon", app: app, search: search)
        enableModifier(named: "Vigilance", app: app, search: search)
        closeSearch(app)
        // Lift the active modifiers clear of the floating search field.
        app.collectionViews.firstMatch.swipeUp(velocity: .slow)
        announce(language, "02-modifiers")
        app.buttons[labels.done].firstMatch.tap()

        announce(language, "01-calculator")

        let whyThisNumber = app.buttons[labels.whyThisNumber].firstMatch
        whyThisNumber.tap()
        app.buttons[labels.allTargets].firstMatch.tap()
        scroll(app, toTop: whyThisNumber, in: results)
        announce(language, "03-breakdown")

        app.buttons["openModifiers"].tap()
        search = app.revealedSearchField()
        XCTAssertTrue(search.exists)
        enableModifier(named: "Striker", app: app, search: search)
        closeSearch(app)
        app.buttons[labels.done].firstMatch.tap()
        // Expanded, the chart takes drags that start on it, so place the header first.
        let header = app.buttons["dpsOverTime"]
        scroll(app, toTop: header, in: results)
        header.tap()
        XCTAssertTrue(app.descendants(matching: .any)["dpsOverTimeChart"].waitForExistence(timeout: 3))
        announce(language, "04-dps-over-time")
    }

    @MainActor
    private func launch(language: String, locale: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchReveal", "-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        return app
    }

    /// Scripts/capture_duo_open.sh watches the log for this line and captures the inner display.
    @MainActor
    private func announce(_ language: String, _ name: String) {
        NSLog("APPSTORE-DUO-SHOT %@-%@", language, name)
        sleep(5)
    }

    /// Drags slowly (no momentum) inside `container` (the app by default) until `element` sits at
    /// `fraction` of its height, so the screenshots frame the same content on every screen size.
    @MainActor
    private func scroll(_ app: XCUIApplication, toTop element: XCUIElement, at fraction: CGFloat = 0.14,
                        in container: XCUIElement? = nil) {
        let area = container ?? app
        let frame = area.frame
        for _ in 0..<15 {
            let delta = element.frame.minY - (frame.minY + frame.height * fraction)
            if abs(delta) < 24 { return }
            let distance = min(abs(delta), frame.height * 0.4) / frame.height
            let start = area.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: delta > 0 ? 0.65 : 0.25))
            let endY = delta > 0 ? 0.65 - distance : 0.25 + distance
            let end = area.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: endY))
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
        if row.value as? String == "1" { return }
        // Tap the switch control itself: XCUITest scrolls it clear of the keyboard and search
        // field first, and a List row only flips when the control is hit, not the label.
        let control = row.switches.firstMatch
        if control.exists { control.tap() } else { row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }
        let switchedOn = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: row)
        wait(for: [switchedOn], timeout: 3)
    }

    /// Pulls the Modifiers sheet up to full height by its bar. Where the bar is vertical (iPhone Duo)
    /// the sheet has no navigation bar element, so its list is swiped instead.
    @MainActor
    private func expandSheet(_ app: XCUIApplication, _ labels: Labels) {
        let sheetBar = app.navigationBars[labels.modifiers]
        guard sheetBar.exists else {
            app.collectionViews.firstMatch.swipeUp(velocity: .slow)
            return
        }
        for _ in 0..<3 where sheetBar.frame.minY > app.frame.height * 0.2 {
            sheetBar.swipeUp()
            sleep(1)
        }
    }

    @MainActor
    private func resetBuild(_ app: XCUIApplication, _ labels: Labels) {
        app.buttons["resetInputs"].tap()
        // The dialog's button carries the same label as the toolbar button that opens it.
        let confirm = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != 'resetInputs'",
                                                       labels.reset)).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.tap()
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
