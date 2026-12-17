import XCTest

extension XCUIApplication {
    /// The search field of the screen on top. Where the bar is vertical (iPhone Duo) the system
    /// shows a Search button in the bar instead, which opens the field.
    @MainActor
    func revealedSearchField(timeout: TimeInterval = 5) -> XCUIElement {
        let field = searchFields.firstMatch
        if field.waitForExistence(timeout: 2) { return field }
        let button = buttons.matching(NSPredicate(format: "label IN %@", ["Search", "Suchen"])).firstMatch
        if button.exists { button.tap() }
        _ = field.waitForExistence(timeout: timeout)
        return field
    }
}

extension XCUIApplication {
    /// The tab at `index`. Where the bar is vertical (iPhone Duo) there is no tab bar element; the
    /// tabs are buttons in the vertical bar, identified by their symbol names.
    @MainActor
    func tab(_ index: Int) -> XCUIElement {
        let tabBar = tabBars.firstMatch
        if tabBar.exists { return tabBar.buttons.element(boundBy: index) }
        return buttons[["scope", "map", "info.circle"][index]]
    }
}
