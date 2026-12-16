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
    }

    @MainActor
    private func launch(language: String, locale: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchReveal", "-AppleLanguages", "(\(language))", "-AppleLocale", locale] + extra
        app.launch()
        return app
    }

    @MainActor
    private func tour(_ app: XCUIApplication) {
        let prefix = app.launchArguments[2].trimmingCharacters(in: CharacterSet(charactersIn: "()"))
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        resetIfPossible(app)
        capture(app, "\(prefix)-01-calculator")

        app.swipeUp()
        capture(app, "\(prefix)-02-inputs")

        let firstField = app.textFields.firstMatch
        if firstField.waitForExistence(timeout: 3) {
            firstField.tap()
            capture(app, "\(prefix)-03-editing")
            app.swipeDown()
        }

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
