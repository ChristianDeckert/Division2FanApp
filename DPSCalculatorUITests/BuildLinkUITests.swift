import XCTest

/// A share link has to reach the import sheet even when the player left the app with another
/// sheet or dialog open. The import sheet is presented from the tab view, below those.
final class BuildLinkUITests: XCTestCase {
    private let link = URL(string: "dpscalculator://build?d=AAAA")!

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testLinkOpenedOverTheModifiersSheetShowsTheImport() {
        let app = launch()
        app.buttons["openModifiers"].tap()
        XCTAssertTrue(app.revealedSearchField().exists)

        app.open(link)
        XCTAssertTrue(app.buttons["cancelImport"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testLinkOpenedOverTheCompareSheetShowsTheImport() {
        let app = launch()
        app.buttons["compareBuilds"].tap()
        XCTAssertTrue(app.buttons["compareRow-A"].waitForExistence(timeout: 5))

        app.open(link)
        XCTAssertTrue(app.buttons["cancelImport"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testLinkOpenedOverTheResetDialogShowsTheImport() {
        let app = launch()
        app.buttons["resetInputs"].tap()
        let dialogButton = NSPredicate(format: "label == 'Reset' AND identifier != 'resetInputs'")
        let confirmReset = app.buttons.matching(dialogButton).firstMatch
        XCTAssertTrue(confirmReset.waitForExistence(timeout: 5))

        app.open(link)
        XCTAssertTrue(app.buttons["cancelImport"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-skipLaunchReveal", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        return app
    }
}
