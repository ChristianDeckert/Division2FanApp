import DamageEngine
import SwiftUI

struct StatInputRow: View {
    let field: InputField
    var focusedField: FocusState<InputField?>.Binding

    @Environment(CalculatorStore.self) private var store
    @Environment(\.locale) private var locale
    @State private var text = ""
    @State private var isUnparseable = false

    private var isFocused: Bool { focusedField.wrappedValue == field }

    private var problem: InputIssue.Problem? {
        if isUnparseable { return .notANumber }
        return store.issues.first { $0.field == field }?.problem
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(alignment: .center, spacing: Theme.Spacing.s) {
                Text(field.title)
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudTextPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField(text: $text, prompt: Text(verbatim: "0")) {
                    Text(field.title)
                }
                .keyboardType(field.allowsDecimals ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .font(.hudValue)
                .foregroundStyle(Color.hudTextPrimary)
                .focused(focusedField, equals: field)
                .frame(width: 120)
                .padding(.vertical, Theme.Spacing.xs)
                .padding(.horizontal, Theme.Spacing.s)
                .background(Color.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(borderColor, lineWidth: isFocused || problem != nil ? 2 : 1)
                )
                Text(verbatim: field.unit)
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudTextSecondary)
                    .frame(width: 36, alignment: .leading)
                    .accessibilityHidden(true)
            }

            if let problem {
                Label {
                    Text(problem.message)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .font(.hudCaption)
                .foregroundStyle(Color.hudWarning)
            } else if isFocused, let hint = field.hint {
                Text(hint)
                    .font(.hudCaption)
                    .foregroundStyle(Color.hudTextSecondary)
            }

            if let range = field.sliderRange {
                Slider(value: sliderValue(in: range), in: range, step: 1) {
                    Text(field.title)
                }
                .tint(Color.shdOrange)
                .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .onAppear { syncText(with: store.input[field]) }
        .onChange(of: text) { _, newText in commit(newText) }
        .onChange(of: store.input[field]) { _, newValue in
            if NumericParsing.parse(text, locale: locale) != newValue {
                syncText(with: newValue)
            }
        }
        .onChange(of: isFocused) { _, focused in
            if !focused, NumericParsing.parse(text, locale: locale) == nil {
                syncText(with: store.input[field])
            }
        }
    }

    private var borderColor: Color {
        if problem != nil { return .hudWarning }
        return isFocused ? .shdOrange : .white.opacity(0.25)
    }

    private func commit(_ newText: String) {
        guard let value = NumericParsing.parse(newText, locale: locale) else {
            isUnparseable = !newText.isEmpty
            return
        }
        isUnparseable = false
        if store.input[field] != value {
            store.input[field] = value
        }
    }

    private func syncText(with value: Double) {
        text = NumericParsing.editingText(for: value, locale: locale)
        isUnparseable = false
    }

    private func sliderValue(in range: ClosedRange<Double>) -> Binding<Double> {
        Binding {
            min(max(store.input[field], range.lowerBound), range.upperBound)
        } set: { newValue in
            store.input[field] = newValue.rounded()
        }
    }
}

struct WeaponClassPicker: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(AudioService.self) private var audio

    var body: some View {
        let current = store.input.weaponClass
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Menu {
                ForEach(WeaponClass.allCases) { weaponClass in
                    Button {
                        store.applyPreset(weaponClass)
                        audio.play(.lootDrop)
                    } label: {
                        if weaponClass == current {
                            Label { Text(weaponClass.title) } icon: { Image(systemName: "checkmark") }
                        } else {
                            Text(weaponClass.title)
                        }
                    }
                }
            } label: {
                HStack {
                    Text("Weapon class")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                    Spacer()
                    Text(current.title)
                        .font(.hudBody)
                        .foregroundStyle(Color.shdOrange)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.shdOrange)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(Text("Weapon class"))
            .accessibilityValue(Text(current.title))

            Text(builtInHint(for: current))
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
        }
    }

    private func builtInHint(for weaponClass: WeaponClass) -> LocalizedStringResource {
        let profile = weaponClass.profile
        let headshot = Int(profile.builtInHeadshotDamage)
        if let core = profile.secondCore {
            return "Choosing a class fills rate of fire, magazine and reload. Built-in bonuses, already part of your stats: Headshot damage \(headshot)\u{00A0}% · \(core.bucket.title) \(Int(core.value))\u{00A0}%"
        }
        return "Choosing a class fills rate of fire, magazine and reload. Built-in bonuses, already part of your stats: Headshot damage \(headshot)\u{00A0}%"
    }
}
