import Testing
@testable import DPSCalculator

/// WCAG contrast for every text/background pairing the design system uses. Backgrounds are the
/// worst case: a panel over a pure white video frame.
@Suite("Theme contrast")
struct ThemeContrastTests {
    static let bodyText = 7.0
    static let largeText = 4.5
    static let nonTextUI = 3.0

    @Test func referenceValues() {
        #expect(abs(Theme.white.contrastRatio(against: Theme.black) - 21) < 0.01)
        #expect(abs(Theme.shdOrange.contrastRatio(against: Theme.black) - 7.1) < 0.1)
    }

    @Test func primaryTextOnPanel() {
        #expect(Theme.white.contrastRatio(against: Theme.panelOverWhite) >= Self.bodyText)
    }

    @Test func secondaryTextOnPanel() {
        #expect(Theme.secondaryText.contrastRatio(against: Theme.panelOverWhite) >= Self.bodyText)
    }

    @Test func blackLabelOnSelectedOrangeChip() {
        #expect(Theme.black.contrastRatio(against: Theme.shdOrange) >= Self.bodyText)
    }

    @Test func orangeHeroNumberOnPanel() {
        #expect(Theme.shdOrange.contrastRatio(against: Theme.panelOverWhite) >= Self.largeText)
    }

    @Test func warningTextOnPanel() {
        #expect(Theme.warning.contrastRatio(against: Theme.panelOverWhite) >= Self.bodyText)
    }

    @Test func accentIconsOnPanel() {
        #expect(Theme.armorAccent.contrastRatio(against: Theme.panelOverWhite) >= Self.nonTextUI)
        #expect(Theme.healthAccent.contrastRatio(against: Theme.panelOverWhite) >= Self.nonTextUI)
    }

    @Test func whiteOnOrangeIsNeverUsedBecauseItFails() {
        #expect(Theme.white.contrastRatio(against: Theme.shdOrange) < Self.largeText)
    }
}
