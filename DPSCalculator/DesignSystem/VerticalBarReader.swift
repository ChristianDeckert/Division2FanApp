import SwiftUI

/// Hands its content whether the toolbar is a vertical bar: on iPhone Duo's outer display, and on
/// its inner display in landscape. Always `false` before iOS 27.1.
struct VerticalBarReader<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        if #available(iOS 27.1, *) {
            VerticalBarEdgeReader(content: content)
        } else {
            content(false)
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalBarEdgeReader<Content: View>: View {
    @Environment(\.toolbarVerticalEdge) private var edge
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        content(edge != nil)
    }
}

/// A sheet's bar button label. Horizontal bars keep the text; a vertical bar shows symbols only
/// and leaves title-only items out, so there the button gets its symbol.
struct BarButtonLabel: View {
    let title: LocalizedStringResource
    let systemImage: String
    var isProminent = false

    var body: some View {
        VerticalBarReader { isVertical in
            if isVertical {
                Label { Text(title) } icon: { Image(systemName: systemImage) }
            } else {
                Text(title).bold(isProminent)
            }
        }
    }
}
