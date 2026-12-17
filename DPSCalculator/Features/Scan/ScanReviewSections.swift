import DamageEngine
import SwiftUI

/// The found and the missing fields of a scan, each found one with a checkbox.
struct ScanReviewSections: View {
    let review: ScanReview
    let currentInput: DamageInput
    let onCheck: @MainActor (InputField, Bool) -> Void
    let onChoose: @MainActor (InputField, Double) -> Void

    var body: some View {
        Section {
            ForEach(review.rows) { row in
                ScanReviewRow(row: row, currentValue: currentInput[row.field]) { isChecked in
                    onCheck(row.field, isChecked)
                } onChoose: { value in
                    onChoose(row.field, value)
                }
            }
        } header: {
            SheetSectionHeader(title: "Found")
        } footer: {
            Text("Apply copies the checked values into the selected build.")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
        }
        .listRowBackground(Color.white.opacity(0.06))

        if !review.undetectedFields.isEmpty {
            Section {
                ForEach(review.undetectedFields) { field in
                    Text(field.title)
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextSecondary)
                }
            } header: {
                SheetSectionHeader(title: "Not found")
            } footer: {
                Text("These stay as they are. Enter them by hand or scan again.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.hudTextSecondary)
            }
            .listRowBackground(Color.white.opacity(0.06))
        }
    }
}

private struct ScanReviewRow: View {
    let row: ScanReview.Row
    let currentValue: Double
    let onCheck: @MainActor (Bool) -> Void
    let onChoose: @MainActor (Double) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Toggle(isOn: Binding(get: { row.isChecked }, set: { onCheck($0) })) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(row.field.title)
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                    let layout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xxs))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.m))
                    layout {
                        if let value = row.chosenValue {
                            valueText("Scanned", value: value, color: .hudTextPrimary)
                        }
                        valueText("Now", value: currentValue, color: .hudTextSecondary)
                    }
                }
            }
            .toggleStyle(CheckboxToggleStyle())
            .disabled(row.chosenValue == nil)
            .accessibilityIdentifier("scanRow-\(row.field.rawValue)")

            if row.detection.values.count > 1 {
                valueChoices
            }
            if let issue = row.detection.issue {
                Label { Text(issue.message) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(.hudCaption)
                    .foregroundStyle(Color.hudWarning)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }

    /// At accessibility sizes the caption goes above the number, so neither breaks mid-word.
    private func valueText(_ title: LocalizedStringResource, value: Double, color: Color) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs))
        return layout {
            Text(title)
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
            Text(verbatim: row.field.valueText(value))
                .font(.hudSmallValue)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private var valueChoices: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Spacing.xs) { choiceButtons }
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) { choiceButtons }
        }
    }

    private var choiceButtons: some View {
        ForEach(Array(row.detection.values.enumerated()), id: \.offset) { index, value in
            let isSelected = value == row.chosenValue
            Button {
                onChoose(value)
            } label: {
                Text(verbatim: row.field.valueText(value))
                    .font(.hudSmallValue)
                    .foregroundStyle(isSelected ? Color.black : Color.hudTextPrimary)
                    .padding(.horizontal, Theme.Spacing.s)
                    .frame(minWidth: 64, minHeight: 44)
                    .modifier(ChipBackground(isSelected: isSelected))
                    .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Use \(row.field.valueText(value))"))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("scanChoice-\(row.field.rawValue)-\(index)")
        }
    }
}

/// A checkbox on the trailing edge; orange when checked.
private struct CheckboxToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        CheckboxToggle(configuration: configuration)
    }
}

private struct CheckboxToggle: View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Theme.Spacing.s) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(configuration.isOn ? Color.shdOrange : Color.hudTextSecondary)
                    .opacity(isEnabled ? 1 : 0.4)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(configuration.isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}

/// Keeps the row's text at full contrast while the checkbox is disabled; only the box fades.
private struct UndimmedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
