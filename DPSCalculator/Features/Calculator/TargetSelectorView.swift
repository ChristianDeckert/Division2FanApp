import DamageEngine
import SwiftUI

struct TargetSelectorView: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HUDSectionHeader(title: "Target")
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Theme.Spacing.xs) {
                    ForEach(Target.allCases) { chip(for: $0) }
                }
            } else {
                Grid(horizontalSpacing: Theme.Spacing.xs, verticalSpacing: Theme.Spacing.xs) {
                    GridRow {
                        chip(for: .armorInCover)
                        chip(for: .armorOutOfCover)
                    }
                    GridRow {
                        chip(for: .healthInCover)
                        chip(for: .healthOutOfCover)
                    }
                    GridRow {
                        chip(for: .mixed)
                            .gridCellColumns(2)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: store.selectedTarget)
    }

    private func chip(for target: Target) -> some View {
        HUDChip(
            title: target.chipTitle,
            subtitle: target.chipSubtitle,
            systemImage: target.systemImage,
            accent: target.accent,
            isSelected: store.selectedTarget == target
        ) {
            store.selectedTarget = target
        }
    }
}
