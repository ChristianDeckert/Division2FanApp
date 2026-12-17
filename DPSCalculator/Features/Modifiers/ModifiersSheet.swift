import DamageEngine
import SwiftUI

struct ModifiersSheet: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    private var matching: [ModifierDefinition] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return store.catalog.modifiers }
        return store.catalog.modifiers.filter {
            $0.name.localizedStandardContains(query) || $0.summary.localizedStandardContains(query)
        }
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var active: [ModifierDefinition] {
        matching.filter(store.isActive)
    }

    private func inactive(of kind: ModifierDefinition.Kind) -> [ModifierDefinition] {
        matching.filter { $0.kind == kind && !store.isActive($0) && $0.applies(to: store.input.weaponClass) }
    }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                // Hidden while searching: on small screens the tall settings would push the
                // results behind the keyboard and search field.
                if !isSearching {
                    Section {
                        Picker(selection: $store.options.overdrive) {
                            ForEach(OverdriveEvent.allCases) { event in
                                Text(event.title).tag(event)
                            }
                        } label: {
                            Text("Overdrive event")
                                .font(.hudBody)
                            Text(store.options.overdrive.summary)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.hudTextSecondary)
                        }
                        .pickerStyle(.menu)
                        Toggle(isOn: $store.options.totalWeaponDamageIsSeparateMultiplier) {
                            Text("Total weapon damage as its own multiplier")
                                .font(.hudBody)
                            Text("Most community sources say yes; some calculators add it to the weapon damage pool.")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.hudTextSecondary)
                        }
                    } header: {
                        SheetSectionHeader(title: "Model")
                    }
                    .listRowBackground(Color.white.opacity(0.06))
                }

                if !active.isEmpty {
                    Section {
                        ForEach(active) { ModifierRow(modifier: $0) }
                    } header: {
                        SheetSectionHeader(title: "Active")
                    }
                    .listRowBackground(Color.shdOrange.opacity(0.14))
                }

                ForEach(ModifierDefinition.Kind.allCases, id: \.self) { kind in
                    let items = inactive(of: kind)
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { ModifierRow(modifier: $0) }
                        } header: {
                            SheetSectionHeader(title: kind.title)
                        }
                        .listRowBackground(Color.white.opacity(0.06))
                    }
                }

                Section {
                    Text("Only effects that are not already part of the Weapon Stats page are listed. Talents for other weapon classes are hidden.")
                    Text("Data: \(store.catalog.gameVersion) · \(store.catalog.dataDate)")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background(Color.hudPanel)
            .safeAreaInset(edge: .bottom) {
                if !store.slotReplacements.isEmpty {
                    SlotReplacementBanner(replacements: store.slotReplacements) {
                        store.dismissSlotReplacements()
                    }
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.bottom, Theme.Spacing.xs)
                }
            }
            .onChange(of: store.slotReplacements) { _, replacements in
                for replacement in replacements {
                    AccessibilityNotification.Announcement(String(localized: replacement.message)).post()
                }
            }
            .searchable(text: $searchText, prompt: Text("Talents, gear sets, exotics"))
            .hudSheetTitle("Modifiers")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        store.clearModifiers()
                    } label: {
                        BarButtonLabel(title: "Clear all", systemImage: "trash")
                    }
                    .disabled(store.selections.isEmpty)
                }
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
        .onDisappear { store.dismissSlotReplacements() }
    }
}

/// Says which modifier the last switch turned off and which gear slot they share.
private struct SlotReplacementBanner: View {
    let replacements: [CalculatorStore.SlotReplacement]
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "arrow.left.arrow.right")
                .foregroundStyle(Color.shdOrange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                ForEach(replacements, id: \.self) { replacement in
                    Text(replacement.message)
                }
            }
            .font(.hudLabel)
            .foregroundStyle(Color.hudTextPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Dismiss"))
        }
        .hudPanel(padding: Theme.Spacing.s)
        // Opaque: unlike other panels it floats over the list, whose text would show through.
        .background(Color.hudPanel, in: ChamferedRectangle())
    }
}

struct ModifierRow: View {
    let modifier: ModifierDefinition
    @Environment(CalculatorStore.self) private var store

    private var selection: ModifierSelection? { store.selection(for: modifier) }
    private var variant: ModifierVariant? {
        selection.flatMap { modifier.variant(id: $0.variantID) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Toggle(isOn: Binding(
                get: { store.isActive(modifier) },
                set: { store.setActive($0, modifier: modifier) }
            )) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    HStack(spacing: Theme.Spacing.xs) {
                        Text(verbatim: modifier.name)
                            .font(.hudBody)
                            .foregroundStyle(Color.hudTextPrimary)
                        BucketBadge(bucket: modifier.primaryBucket)
                        if modifier.confidence == .disputed {
                            Text("Disputed")
                                .font(.hudCaption)
                                .textCase(.uppercase)
                                .foregroundStyle(Color.hudWarning)
                        }
                    }
                    Text(verbatim: modifier.summary)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.hudTextSecondary)
                    if !store.isApplicable(modifier) {
                        Label {
                            Text("Not active for \(store.input.weaponClass.title)")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                        }
                        .font(.hudCaption)
                        .foregroundStyle(Color.hudWarning)
                    } else if let gain = store.dpsGain(of: modifier) {
                        Text("\(gain.percentChangeText) DPS")
                            .font(.hudSmallValue)
                            .foregroundStyle(store.isActive(modifier) ? Color.shdOrange : Color.hudTextPrimary)
                    }
                    if !store.isActive(modifier) {
                        let replaced = store.modifiersReplaced(byActivating: modifier)
                        if !replaced.isEmpty {
                            Label {
                                Text("Replaces \(replaced.map(\.name).formatted(.list(type: .and)))")
                            } icon: {
                                Image(systemName: "arrow.left.arrow.right")
                            }
                            .font(.hudCaption)
                            .foregroundStyle(Color.hudTextSecondary)
                        }
                    }
                }
            }
            .tint(Color.shdOrange)
            .sensoryFeedback(.impact(weight: .light), trigger: store.isActive(modifier))

            if let selection, let variant {
                if modifier.variants.count > 1 {
                    Picker(selection: Binding(
                        get: { selection.variantID },
                        set: { store.setVariant($0, for: modifier) }
                    )) {
                        ForEach(modifier.variants) { Text(verbatim: $0.label).tag($0.id) }
                    } label: {
                        Text("Variant")
                    }
                    .pickerStyle(.segmented)
                }
                if variant.isStacking {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        HStack {
                            Text(verbatim: modifier.stackLabel ?? "")
                                .font(.hudCaption)
                                .foregroundStyle(Color.hudTextSecondary)
                            Spacer()
                            Text(verbatim: "\(min(selection.stacks, variant.maxStacks)) / \(variant.maxStacks)")
                                .font(.hudSmallValue)
                                .foregroundStyle(Color.hudTextPrimary)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(min(selection.stacks, variant.maxStacks)) },
                                set: { store.setStacks(Int($0.rounded()), for: modifier) }
                            ),
                            in: 0...Double(variant.maxStacks),
                            step: 1
                        ) {
                            Text(verbatim: modifier.stackLabel ?? modifier.name)
                        }
                        .tint(Color.shdOrange)
                    }
                }
                if let note = modifier.note {
                    Text(verbatim: note)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.hudTextSecondary)
                }
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }
}

private struct BucketBadge: View {
    let bucket: Bucket

    var body: some View {
        Text(verbatim: bucket.badge)
            .font(.hudCaption)
            .foregroundStyle(Color.hudTextPrimary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.shdOrange, lineWidth: 1.5))
            .accessibilityLabel(Text(bucket.title))
    }
}
