import XCTest

/// Produces the App Store screenshots. Run on an iPhone 17 Pro Max simulator (6.9", 1320 × 2868)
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
        let intel: String
        let modifiers: String

        static let english = Labels(reset: "Reset", done: "Done", whyThisNumber: "Why this number",
                                    allTargets: "All targets", intel: "Intel", modifiers: "Modifiers")
        static let german = Labels(reset: "Zurücksetzen", done: "Fertig", whyThisNumber: "Wie die Zahl entsteht",
                                   allTargets: "Alle Ziele", intel: "Intel", modifiers: "Modifikatoren")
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
        enableModifier(named: "Glass Cannon", app: app, search: search)
        enableModifier(named: "Vigilance", app: app, search: search)
        let closeLabels = NSPredicate(format: "label ==[c] %@ OR label ==[c] %@ OR label == %@", "close", "cancel", "Schließen")
        let closeSearch = app.buttons.matching(closeLabels).firstMatch
        if closeSearch.exists { closeSearch.tap() }
        let sheetBar = app.navigationBars[labels.modifiers]
        for _ in 0..<3 where sheetBar.frame.minY > app.frame.height * 0.2 {
            sheetBar.swipeUp()
            sleep(1)
        }
        capture(app, language, "04-modifiers")
        app.buttons[labels.done].firstMatch.tap()

        capture(app, language, "01-calculator")

        app.swipeUp()
        app.buttons[labels.whyThisNumber].firstMatch.tap()
        app.buttons[labels.allTargets].firstMatch.tap()
        capture(app, language, "02-breakdown")

        app.swipeUp()
        app.swipeUp()
        capture(app, language, "03-inputs")

        app.swipeUp()
        capture(app, language, "05-scenario")

        app.tabBars.buttons[labels.intel].tap()
        app.swipeUp()
        app.swipeUp()
        capture(app, language, "06-sources")
    }

    @MainActor
    private func enableModifier(named name: String, app: XCUIApplication, search: XCUIElement) {
        search.tap()
        let current = (search.value as? String) ?? ""
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + name)
        let toggle = app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        // SwiftUI toggles in a List only flip when the switch itself is hit, not the label.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ language: String, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "appstore-\(language)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
