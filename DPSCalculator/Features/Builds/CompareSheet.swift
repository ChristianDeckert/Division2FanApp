import DamageEngine
import SwiftUI

/// Every build that holds something, against the selected target, relative to the current one.
struct CompareSheet: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let summaries = store.buildSummaries()
        let current = summaries.first { $0.slot == store.selectedSlot }?.report?[store.selectedTarget]
        NavigationStack {
            List {
                Section {
                    ForEach(summaries) { summary in
                        Button {
                            store.selectBuild(summary.slot)
                            dismiss()
                        } label: {
                            CompareRow(summary: summary, target: store.selectedTarget, current: current,
                                       isCurrent: summary.slot == store.selectedSlot)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("compareRow-\(summary.slot.rawValue)")
                    }
                } header: {
                    SheetSectionHeader(title: store.selectedTarget.title)
                }
                .listRowBackground(Color.white.opacity(0.06))

                Section {
                    Text("Tap a build to switch to it. Empty slots are left out.")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(Color.hudPanel)
            .hudSheetTitle("Compare builds")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        BarButtonLabel(title: "Done", systemImage: "checkmark", isProminent: true)
                    }
                }
            }
            .hudNavigationBar()
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color.hudPanel)
        .tint(Color.shdOrange)
    }
}

private struct CompareRow: View {
    let summary: CalculatorStore.BuildSummary
    let target: Target
    let current: TargetResult?
    let isCurrent: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var metricsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.m))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(spacing: Theme.Spacing.xs) {
                SlotBadge(slot: summary.slot)
                Group {
                    if let name = summary.name {
                        Text(verbatim: name)
                    } else {
                        Text(summary.slot.title)
                    }
                }
                .font(.hudBody)
                .foregroundStyle(Color.hudTextPrimary)
                Spacer(minLength: 0)
                if isCurrent {
                    Text("Current")
                        .font(.hudCaption)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.shdOrange)
                }
            }
            if let result = summary.report?[target] {
                metricsLayout {
                    CompareMetric(title: "Sustained DPS", value: result.sustainedDPS,
                                  reference: isCurrent ? nil : current?.sustainedDPS)
                    CompareMetric(title: "Burst DPS", value: result.burstDPS,
                                  reference: isCurrent ? nil : current?.burstDPS)
                    CompareMetric(title: "Average hit", value: result.averageHit,
                                  reference: isCurrent ? nil : current?.averageHit)
                }
            } else {
                Label {
                    Text("Check your inputs")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .font(.hudLabel)
                .foregroundStyle(Color.hudWarning)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

private struct CompareMetric: View {
    let title: LocalizedStringResource
    let value: Double
    /// The current build's value; `nil` for the current build itself.
    let reference: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.hudCaption)
                .textCase(.uppercase)
                .foregroundStyle(Color.hudTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(value.damageText)
                .font(.hudSmallValue)
                .foregroundStyle(Color.hudTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let reference, reference > 0 {
                Text((value / reference - 1).percentChangeText)
                    .font(.hudSmallValue)
                    .foregroundStyle(Color.hudTextSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SlotBadge: View {
    let slot: BuildSlot

    var body: some View {
        Text(verbatim: slot.rawValue)
            .font(.hudHeadline)
            .foregroundStyle(Color.hudTextPrimary)
            .frame(minWidth: 28, minHeight: 28)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.shdOrange, lineWidth: 1.5))
            .accessibilityLabel(Text(slot.title))
    }
}
