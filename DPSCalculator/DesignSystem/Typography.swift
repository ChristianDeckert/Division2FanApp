import SwiftUI

nonisolated enum Typography {
    // The PostScript names don't match the file names: Borda-Bold.ttf registers as
    // "Borda-Regular5" and Borda-ExtraBold.ttf as "Borda-Regular4". A wrong name makes
    // Font.custom fall back to the system font without any error.
    static let bordaBold = "Borda-Regular5"
    static let bordaExtraBold = "Borda-Regular4"
}

extension Font {
    static let hudTitle = Font.custom(Typography.bordaExtraBold, size: 26, relativeTo: .title)
    static let hudHeadline = Font.custom(Typography.bordaExtraBold, size: 17, relativeTo: .headline)
    static let hudBody = Font.custom(Typography.bordaBold, size: 17, relativeTo: .body)
    static let hudLabel = Font.custom(Typography.bordaBold, size: 15, relativeTo: .subheadline)
    static let hudCaption = Font.custom(Typography.bordaBold, size: 13, relativeTo: .caption)

    static let hudValue = Font.system(.title3, design: .default, weight: .bold).monospacedDigit()
    static let hudSmallValue = Font.system(.body, design: .default, weight: .bold).monospacedDigit()
}

struct HUDHeroNumberStyle: ViewModifier {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: .black).monospacedDigit())
            .minimumScaleFactor(0.5)
            .lineLimit(1)
    }
}

extension View {
    func hudHeroNumber() -> some View {
        modifier(HUDHeroNumberStyle())
    }
}
