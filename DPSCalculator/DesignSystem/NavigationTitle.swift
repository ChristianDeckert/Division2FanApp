import SwiftUI

extension View {
    /// The inline title of a tab screen, in the HUD headline style.
    func hudScreenTitle(_ title: LocalizedStringResource) -> some View {
        navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.hudHeadline)
                        .textCase(.uppercase)
                        .modifier(BarTitleStyle())
                }
            }
    }

    /// The inline title of a sheet. Long German titles don't fit between two text buttons, so the
    /// title shrinks to fit instead of being cut off.
    func hudSheetTitle(_ title: LocalizedStringResource) -> some View {
        navigationTitle(Text(title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline)
                        .modifier(BarTitleStyle())
                }
            }
    }
}

private struct BarTitleStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Color.hudTextPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            // The bar keeps its height, so like the system title the text stops growing here.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityAddTraits(.isHeader)
    }
}
