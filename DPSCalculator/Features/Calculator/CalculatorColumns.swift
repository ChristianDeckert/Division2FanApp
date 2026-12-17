import SwiftUI

/// The calculator's width and, on a foldable display, the fold where it runs top to bottom.
struct PaneGeometry {
    var width: CGFloat
    /// Leading and trailing edge of the fold, margins included.
    var verticalFold: ClosedRange<CGFloat>?

    init(proxy: GeometryProxy) {
        width = proxy.size.width
        verticalFold = nil
        // Inactive folds count too, so the columns sit at the fold whether the device is flat or
        // folded, and folding it moves nothing.
        if #available(iOS 27.1, *),
           let fold = proxy.reservedRegions(kind: .division, options: .includeInactive).first?.frame,
           fold.height > fold.width {
            verticalFold = fold.minX...fold.maxX
        }
    }
}

/// Results beside inputs, on a display that is wide in both size classes: iPhone Duo's inner
/// display in landscape. The results take the leading side of the fold, the inputs the trailing.
struct CalculatorColumns {
    /// An input row needs its label, the 120 pt field, the unit and the panel margins.
    static let minimumWidth: CGFloat = 340

    let resultsWidth: CGFloat
    let gap: CGFloat

    init?(geometry: PaneGeometry) {
        if let fold = geometry.verticalFold {
            resultsWidth = fold.lowerBound
            gap = fold.upperBound - fold.lowerBound
        } else {
            resultsWidth = (geometry.width / 2).rounded(.down)
            gap = 0
        }
        guard resultsWidth >= Self.minimumWidth,
              geometry.width - resultsWidth - gap >= Self.minimumWidth else { return nil }
    }
}
