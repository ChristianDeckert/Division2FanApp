import SwiftUI

/// A rectangle with two cut corners (top-leading, bottom-trailing) — the SHD panel silhouette.
nonisolated struct ChamferedRectangle: InsettableShape {
    var chamfer: CGFloat = Theme.chamfer
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(dx: inset, dy: inset)
        let cut = min(chamfer, rect.width / 4, rect.height / 4)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cut))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> ChamferedRectangle {
        var copy = self
        copy.inset += amount
        return copy
    }
}

/// Solid content panel. Every text and number sits on one of these, never on the video.
struct HUDPanel: ViewModifier {
    var padding: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let opaque = reduceTransparency || contrast == .increased
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color.hudPanel.opacity(opaque ? 1 : Theme.panelOpacity),
                in: ChamferedRectangle()
            )
            .overlay(
                ChamferedRectangle()
                    .strokeBorder(Color.hudHairline, lineWidth: contrast == .increased ? 2 : 1)
            )
    }
}

/// Translucent surface for controls only (chips, small buttons). Liquid Glass on iOS 26.
struct HUDGlass<S: Shape>: ViewModifier {
    var shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color.hudPanel, in: shape)
        } else if #available(iOS 26, *) {
            content.glassEffect(.regular.tint(.black.opacity(0.55)).interactive(), in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .overlay(shape.stroke(Color.white.opacity(0.12), lineWidth: 1))
        }
    }
}

extension View {
    func hudPanel(padding: CGFloat = Theme.Spacing.m) -> some View {
        modifier(HUDPanel(padding: padding))
    }

    func hudGlass(in shape: some Shape = RoundedRectangle(cornerRadius: Theme.chipRadius)) -> some View {
        modifier(HUDGlass(shape: shape))
    }
}

/// Orange corner brackets, drawn around the hero readout.
struct HUDBrackets: View {
    var length: CGFloat = 14
    var lineWidth: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            Path { path in
                path.move(to: CGPoint(x: 0, y: length))
                path.addLine(to: .zero)
                path.addLine(to: CGPoint(x: length, y: 0))
                path.move(to: CGPoint(x: size.width - length, y: size.height))
                path.addLine(to: CGPoint(x: size.width, y: size.height))
                path.addLine(to: CGPoint(x: size.width, y: size.height - length))
            }
            .stroke(Color.shdOrange, style: StrokeStyle(lineWidth: lineWidth, lineCap: .square))
        }
        .accessibilityHidden(true)
    }
}

struct HUDSectionHeader: View {
    let title: LocalizedStringResource

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Rectangle()
                .fill(Color.shdOrange)
                .frame(width: 4, height: 18)
            Text(title)
                .font(.hudHeadline)
                .textCase(.uppercase)
                .tracking(1)
                .foregroundStyle(Color.hudTextPrimary)
        }
        .padding(.horizontal, Theme.Spacing.xs)
        .padding(.vertical, Theme.Spacing.xs)
        .background(Color.hudPanel.opacity(Theme.panelOpacity), in: Capsule())
        .accessibilityAddTraits(.isHeader)
    }
}

/// Section header inside a sheet's list, where the list already provides the solid background.
struct SheetSectionHeader: View {
    let title: LocalizedStringResource

    var body: some View {
        Text(title)
            .font(.hudHeadline)
            .tracking(1)
            .foregroundStyle(Color.hudTextPrimary)
    }
}

/// Selectable chip: orange fill with black bold label when selected (white on orange fails
/// contrast), glass with white label otherwise.
struct HUDChip: View {
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    var systemImage: String?
    var accent: Color?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(isSelected ? Color.black : (accent ?? Color.hudTextPrimary))
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.hudLabel)
                    if let subtitle {
                        Text(subtitle)
                            .font(.hudCaption)
                    }
                }
                .foregroundStyle(isSelected ? Color.black : Color.hudTextPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, Theme.Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: subtitle == nil ? .center : .leading)
            .modifier(ChipBackground(isSelected: isSelected))
            .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct ChipBackground: ViewModifier {
    let isSelected: Bool

    func body(content: Content) -> some View {
        if isSelected {
            content.background(Color.shdOrange, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        } else {
            content.hudGlass()
        }
    }
}
