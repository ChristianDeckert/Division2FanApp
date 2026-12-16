import DamageEngine
import OSLog
import SwiftUI

/// Reads a pasted or opened link, shows what it holds and imports one build into a chosen slot.
/// Nothing changes until Import is tapped.
struct BuildImportSheet: View {
    let onImported: () -> Void

    @Environment(CalculatorStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var link: String
    @State private var parsed: Result<BuildImport, BuildImportError>?
    @State private var candidateID: ImportCandidate.ID?
    @State private var targetSlot: BuildSlot?
    @State private var importCount = 0

    init(link: String?, onImported: @escaping () -> Void) {
        _link = State(initialValue: link ?? "")
        self.onImported = onImported
    }

    private var buildImport: BuildImport? {
        if case let .success(buildImport) = parsed { return buildImport }
        return nil
    }

    private var candidate: ImportCandidate? {
        buildImport?.candidates.first { $0.id == candidateID }
    }

    var body: some View {
        NavigationStack {
            List {
                linkSection
                if case let .failure(error) = parsed {
                    Section {
                        Label { Text(error.message) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                            .font(.hudLabel)
                            .foregroundStyle(Color.hudWarning)
                            .accessibilityIdentifier("importError")
                    }
                    .listRowBackground(Color.white.opacity(0.06))
                }
                if let buildImport, let candidate {
                    if buildImport.candidates.count > 1 {
                        candidatePicker(buildImport)
                    }
                    ImportSummary(candidate: candidate, source: buildImport.source)
                    ImportNotes(notes: candidate.notes)
                    slotSection
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
            .background(Color.hudPanel)
            .navigationTitle(Text("Import build"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text("Cancel")
                    }
                    .accessibilityIdentifier("cancelImport")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        importCandidate()
                    } label: {
                        Text("Import").bold()
                    }
                    .disabled(candidate == nil || targetSlot == nil)
                    .accessibilityIdentifier("confirmImport")
                }
            }
            .hudNavigationBar()
        }
        .presentationBackground(Color.hudPanel)
        .tint(Color.shdOrange)
        .onChange(of: link, initial: true) { parse() }
        .sensoryFeedback(.success, trigger: importCount)
    }

    private var linkSection: some View {
        Section {
            TextField(text: $link, prompt: Text("Paste a link"), axis: .vertical) {
                Text("Link")
            }
            .lineLimit(1...4)
            .font(.footnote.monospaced())
            .foregroundStyle(Color.hudTextPrimary)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier("importLink")
            PasteButton(payloadType: String.self, onPaste: Self.pasteHandler(into: $link))
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)
        } header: {
            SheetSectionHeader(title: "Link")
        } footer: {
            Text("Accepts DPS Calculator share links and djtickle calculator links. Nothing is downloaded.")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
        }
        .listRowBackground(Color.white.opacity(0.06))
    }

    /// PasteButton may call back off the main thread.
    nonisolated private static func pasteHandler(into link: Binding<String>) -> @Sendable ([String]) -> Void {
        { strings in
            guard let pasted = strings.first else { return }
            Task { @MainActor in link.wrappedValue = pasted }
        }
    }

    private func candidatePicker(_ buildImport: BuildImport) -> some View {
        Section {
            ForEach(buildImport.candidates) { candidate in
                Button {
                    candidateID = candidate.id
                } label: {
                    HStack {
                        candidate.title(from: buildImport.source)
                            .font(.hudBody)
                            .foregroundStyle(Color.hudTextPrimary)
                        Spacer(minLength: 0)
                        if candidate.id == candidateID {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.bold))
                                .foregroundStyle(Color.shdOrange)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(candidate.id == candidateID ? .isSelected : [])
            }
        } header: {
            SheetSectionHeader(title: "Builds in this link")
        }
        .listRowBackground(Color.white.opacity(0.06))
    }

    private var slotSection: some View {
        Section {
            Grid(horizontalSpacing: Theme.Spacing.xs, verticalSpacing: Theme.Spacing.xs) {
                GridRow {
                    slotChip(.a)
                    slotChip(.b)
                }
                GridRow {
                    slotChip(.c)
                    slotChip(.d)
                }
            }
            .padding(.vertical, Theme.Spacing.xxs)
            if let targetSlot, !store.isEmpty(targetSlot) {
                Label {
                    Text("Importing replaces \(targetSlot.title).")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .font(.hudLabel)
                .foregroundStyle(Color.hudWarning)
            }
        } header: {
            SheetSectionHeader(title: "Import into")
        }
        .listRowBackground(Color.white.opacity(0.06))
    }

    private func slotChip(_ slot: BuildSlot) -> some View {
        Button {
            targetSlot = slot
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(slot.title)
                    .font(.hudLabel)
                Group {
                    if store.isEmpty(slot) {
                        Text("Empty")
                    } else if let name = store.build(in: slot).name {
                        Text(verbatim: name)
                    } else {
                        Text("Unnamed")
                    }
                }
                .font(.hudCaption)
                .lineLimit(1)
            }
            .foregroundStyle(targetSlot == slot ? Color.black : Color.hudTextPrimary)
            .padding(.horizontal, Theme.Spacing.s)
            .padding(.vertical, Theme.Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .modifier(ChipBackground(isSelected: targetSlot == slot))
            .contentShape(RoundedRectangle(cornerRadius: Theme.chipRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(targetSlot == slot ? .isSelected : [])
        .accessibilityIdentifier("importSlot-\(slot.rawValue)")
    }

    private func parse() {
        let text = link.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            parsed = nil
            return
        }
        do {
            let buildImport = try store.importer.parse(text)
            parsed = .success(buildImport)
            if !buildImport.candidates.contains(where: { $0.id == candidateID }) {
                candidateID = buildImport.candidates.first?.id
            }
            if targetSlot == nil {
                targetSlot = store.firstEmptySlot
            }
        } catch {
            BuildImporter.logger.error("Link could not be imported: \(String(describing: error), privacy: .public)")
            parsed = .failure(error)
        }
    }

    private func importCandidate() {
        guard let candidate, let targetSlot else { return }
        store.importBuild(candidate.build, into: targetSlot)
        importCount += 1
        onImported()
        dismiss()
    }
}

private struct ImportSummary: View {
    private static let alwaysShown = InputField.weaponGroup + InputField.critGroup + [.accuracy, .headshotRate]

    let candidate: ImportCandidate
    let source: ImportSource
    @Environment(CalculatorStore.self) private var store

    var body: some View {
        let build = candidate.build
        let input = build.input
        Section {
            SummaryRow(title: "Weapon class") { Text(input.weaponClass.title) }
            if let gun = input.weaponName {
                SummaryRow(title: "Gun") { Text(verbatim: gun) }
            }
            ForEach(InputField.displayOrder.filter { Self.isShown($0, in: input) }) { field in
                SummaryRow(title: field.title) {
                    Text(verbatim: Self.valueText(input[field], unit: field.unit))
                        .font(.hudSmallValue)
                }
            }
            if build.options.overdrive != .none {
                SummaryRow(title: "Overdrive event") { Text(build.options.overdrive.title) }
            }
            ForEach(store.catalog.resolve(build.selections).active, id: \.definition.id) { modifier in
                SummaryRow(title: "Modifier") { Text(verbatim: Self.modifierText(modifier)) }
            }
            if case let .report(report) = store.evaluate(build) {
                SummaryRow(title: "Sustained DPS") {
                    Text(report[store.selectedTarget].sustainedDPS.damageText)
                        .font(.hudSmallValue)
                        .foregroundStyle(Color.shdOrange)
                }
            }
        } header: {
            candidate.title(from: source)
                .font(.hudHeadline)
                .tracking(1)
                .foregroundStyle(Color.hudTextPrimary)
        }
        .listRowBackground(Color.white.opacity(0.06))
    }

    /// Fight scenario shares only when they differ from the defaults, which djtickle builds get.
    private static func isShown(_ field: InputField, in input: DamageInput) -> Bool {
        if alwaysShown.contains(field) { return true }
        if InputField.bonusGroup.contains(field) { return input[field] != 0 }
        return input[field] != DamageInput.example[field]
    }

    private static func valueText(_ value: Double, unit: String) -> String {
        let number = value.formatted(.number.precision(.fractionLength(0...2)))
        return unit.isEmpty ? number : "\(number)\u{00A0}\(unit)"
    }

    private static func modifierText(_ modifier: ActiveModifier) -> String {
        var parts = [modifier.definition.name]
        if modifier.definition.variants.count > 1 {
            parts.append(modifier.variant.label)
        }
        if modifier.variant.isStacking {
            parts.append("\(modifier.stacks)/\(modifier.variant.maxStacks)")
        }
        return parts.joined(separator: " · ")
    }
}

private struct SummaryRow<Value: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder var value: Value

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Text(title)
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextSecondary)
            Spacer(minLength: Theme.Spacing.xs)
            value
                .font(.hudBody)
                .foregroundStyle(Color.hudTextPrimary)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ImportNotes: View {
    let notes: [ImportNote]

    var body: some View {
        let notImported = notes.filter(\.isNotImported)
        let changed = notes.filter { !$0.isNotImported }
        if !notImported.isEmpty {
            noteSection(notImported, title: "Not imported")
        }
        if !changed.isEmpty {
            noteSection(changed, title: "Changed on import")
        }
    }

    private func noteSection(_ notes: [ImportNote], title: LocalizedStringResource) -> some View {
        Section {
            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                Text(note.message)
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudTextPrimary)
            }
        } header: {
            SheetSectionHeader(title: title)
        }
        .listRowBackground(Color.white.opacity(0.06))
    }
}
