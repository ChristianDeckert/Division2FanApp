import SwiftUI

/// An sRGB color whose components stay readable, so contrast can be computed and tested.
nonisolated struct RGBColor: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }

    func opacity(_ alpha: Double, over background: RGBColor) -> RGBColor {
        RGBColor(
            red: red * alpha + background.red * (1 - alpha),
            green: green * alpha + background.green * (1 - alpha),
            blue: blue * alpha + background.blue * (1 - alpha)
        )
    }

    var relativeLuminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func contrastRatio(against other: RGBColor) -> Double {
        let lighter = max(relativeLuminance, other.relativeLuminance)
        let darker = min(relativeLuminance, other.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

nonisolated enum Theme {
    static let shdOrange = RGBColor(hex: 0xED7333)
    static let panelBase = RGBColor(hex: 0x0E0F12)
    static let white = RGBColor(hex: 0xFFFFFF)
    static let black = RGBColor(hex: 0x000000)
    static let armorAccent = RGBColor(hex: 0x4FC3F7)
    static let healthAccent = RGBColor(hex: 0xFF5A5F)
    static let warning = RGBColor(hex: 0xFFC247)

    static let panelOpacity = 0.92
    static let secondaryTextOpacity = 0.78
    static let videoDimming = 0.62
    static let showcaseDimming = 0.15

    /// The panel as it looks over the brightest possible video frame — the worst case for
    /// contrast, since text never sits directly on the video.
    static let panelOverWhite = panelBase.opacity(panelOpacity, over: white)
    static let secondaryText = white.opacity(secondaryTextOpacity, over: panelOverWhite)

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
    }

    /// Widest a single column of panels gets, so wide displays add margin instead of stretching.
    static let readableWidth: CGFloat = 560
    static let chamfer: CGFloat = 12
    static let chipRadius: CGFloat = 8
}

extension Color {
    static let shdOrange = Theme.shdOrange.color
    static let hudPanel = Theme.panelBase.color
    static let hudTextPrimary = Theme.white.color
    static let hudTextSecondary = Theme.white.color.opacity(Theme.secondaryTextOpacity)
    static let hudHairline = Theme.shdOrange.color.opacity(0.45)
    static let armorAccent = Theme.armorAccent.color
    static let healthAccent = Theme.healthAccent.color
    static let hudWarning = Theme.warning.color
}
