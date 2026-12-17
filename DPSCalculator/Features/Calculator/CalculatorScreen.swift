import DamageEngine
import SwiftUI

struct CalculatorScreen: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(LaunchReveal.self) private var launchReveal
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var focusedField: InputField?
    @State private var showsModifiers = false
    @State private var confirmsReset = false
    @State private var resetCount = 0

    var body: some View {
        // The columns are worked out during layout instead of being stored as state: on iPhone Duo
        // a stored measurement moved the layout by fractions of a point and re-measured endlessly.
        GeometryReader { proxy in
            content(columns: columns(in: PaneGeometry(proxy: proxy)))
        }
        .scrollDismissesKeyboard(.interactively)
        .overlay {
            if !launchReveal.isRevealed {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { launchReveal.reveal() }
            }
        }
        .hudScreenTitle("DPS Calculator")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    confirmsReset = true
                } label: {
                    Label { Text("Reset") } icon: { Image(systemName: "arrow.counterclockwise") }
                }
                .accessibilityIdentifier("resetInputs")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showsModifiers = true
                } label: {
                    Label { Text("Modifiers") } icon: { Image(systemName: "slider.horizontal.3") }
                        .labelStyle(.titleAndIcon)
                        .font(.hudLabel)
                }
                .badge(store.selections.count)
                .accessibilityIdentifier("openModifiers")
                // A vertical bar (iPhone Duo) keeps the badge it first showed; a new identity per
                // count makes it rebuild the item. Looks redundant next to the badge.
                .id(store.selections.count)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Button { moveFocus(by: -1) } label: {
                    Label { Text("Previous field") } icon: { Image(systemName: "chevron.up") }
                }
                .disabled(focusedField == InputField.displayOrder.first)
                Button { moveFocus(by: 1) } label: {
                    Label { Text("Next field") } icon: { Image(systemName: "chevron.down") }
                }
                .disabled(focusedField == InputField.displayOrder.last)
                Spacer()
                Button { focusedField = nil } label: { Text("Done").bold() }
            }
        }
        .hudNavigationBar()
        .sheet(isPresented: $showsModifiers) {
            ModifiersSheet()
        }
        .confirmationDialog(Text("Reset all inputs and modifiers?"), isPresented: $confirmsReset, titleVisibility: .visible) {
            Button(role: .destructive) {
                store.reset()
                resetCount += 1
            } label: {
                Text("Reset")
            }
        }
        .sensoryFeedback(.success, trigger: resetCount)
    }

    private func columns(in geometry: PaneGeometry) -> CalculatorColumns? {
        guard horizontalSizeClass == .regular, verticalSizeClass == .regular else { return nil }
        return CalculatorColumns(geometry: geometry)
    }

    /// The results column is the same view in both layouts, so unfolding or rotating keeps its
    /// scroll position and open panels; only the inputs move to a column of their own.
    private func content(columns: CalculatorColumns?) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    results
                    if columns == nil {
                        inputs
                    }
                }
                .padding(Theme.Spacing.m)
                .frame(maxWidth: Theme.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .frame(width: columns?.resultsWidth)
            .safeAreaInset(edge: .bottom) {
                if columns == nil { liveDPSPill }
            }
            .accessibilityIdentifier("resultsColumn")
            if let columns {
                Color.clear
                    .frame(width: columns.gap)
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        inputs
                    }
                    .padding(Theme.Spacing.m)
                }
                .safeAreaInset(edge: .bottom) { liveDPSPill }
                .accessibilityIdentifier("inputsColumn")
            }
        }
    }

    @ViewBuilder
    private var results: some View {
        BuildBar()
            .revealOnLaunch(order: 0)
        if let notice = store.restoreNotice {
            RestoreNoticeBanner(notice: notice) { store.restoreNotice = nil }
                .revealOnLaunch(order: 0)
        }
        HeroReadoutView()
            .revealOnLaunch(order: 0)
        TargetSelectorView()
            .revealOnLaunch(order: 1)
        if let report = store.report {
            let result = report[store.selectedTarget]
            ShotBreakdownView(result: result, magazineSize: report.effectiveMagazineSize,
                              timeToEmptySeconds: report.timeToEmptySeconds)
                .revealOnLaunch(order: 2)
            DamageBreakdownView(steps: report.breakdown(for: store.selectedTarget), averageHit: result.averageHit)
                .revealOnLaunch(order: 3)
            DPSTimelineView()
                .revealOnLaunch(order: 4)
            TargetMatrixView(report: report)
                .revealOnLaunch(order: 5)
        }
    }

    @ViewBuilder
    private var inputs: some View {
        InputGroup(title: "Weapon", fields: InputField.weaponGroup, focusedField: $focusedField) {
            ScanStatsButton()
            GunPickerRow()
            WeaponClassPicker()
        }
        .revealOnLaunch(order: 6)
        InputGroup(title: "Crits & headshots", fields: InputField.critGroup, focusedField: $focusedField)
            .revealOnLaunch(order: 7)
        InputGroup(title: "Bonuses", fields: InputField.bonusGroup, focusedField: $focusedField)
            .revealOnLaunch(order: 8)
        InputGroup(title: "Fight scenario", fields: InputField.scenarioGroup, focusedField: $focusedField)
            .revealOnLaunch(order: 9)
    }

    @ViewBuilder
    private var liveDPSPill: some View {
        if focusedField != nil, let report = store.report {
            LiveDPSPill(value: report[store.selectedTarget].sustainedDPS)
                .padding(.bottom, Theme.Spacing.xs)
        }
    }

    private func moveFocus(by offset: Int) {
        guard let current = focusedField,
              let index = InputField.displayOrder.firstIndex(of: current) else { return }
        let next = index + offset
        guard InputField.displayOrder.indices.contains(next) else { return }
        focusedField = InputField.displayOrder[next]
    }
}

private struct InputGroup<Header: View>: View {
    let title: LocalizedStringResource
    let fields: [InputField]
    var focusedField: FocusState<InputField?>.Binding
    @ViewBuilder var header: Header

    init(title: LocalizedStringResource, fields: [InputField], focusedField: FocusState<InputField?>.Binding,
         @ViewBuilder header: () -> Header = { EmptyView() }) {
        self.title = title
        self.fields = fields
        self.focusedField = focusedField
        self.header = header()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HUDSectionHeader(title: title)
                .padding(.top, Theme.Spacing.xs)
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                header
                ForEach(fields) { field in
                    StatInputRow(field: field, focusedField: focusedField)
                }
            }
            .hudPanel()
        }
    }
}

private struct LiveDPSPill: View {
    let value: Double

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Text("Sustained DPS")
                .font(.hudCaption)
                .textCase(.uppercase)
                .foregroundStyle(Color.hudTextSecondary)
            Text(value.damageText)
                .font(.hudValue)
                .foregroundStyle(Color.shdOrange)
                .contentTransition(.numericText(value: value))
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.xs)
        .background(Color.hudPanel, in: Capsule())
        .overlay(Capsule().stroke(Color.hudHairline, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

private struct RestoreNoticeBanner: View {
    let notice: CalculatorStore.RestoreNotice
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.hudWarning)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                if notice.stateWasReset {
                    Text("Your saved inputs couldn't be restored and were reset to the defaults.")
                }
                if notice.droppedModifierCount > 0 {
                    Text("\(notice.droppedModifierCount) saved modifiers no longer exist and were removed.")
                }
                if !notice.switchedOffModifiers.isEmpty {
                    Text("Only one modifier fits each gear slot, so these saved ones were switched off: \(notice.switchedOffModifiers.formatted(.list(type: .and)))")
                }
                ForEach(notice.unknownWeaponNames, id: \.self) { name in
                    Text("The saved gun \(name) is no longer in the gun list. Its values were kept.")
                }
            }
            .font(.hudLabel)
            .foregroundStyle(Color.hudTextPrimary)
            Spacer(minLength: 0)
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.body.weight(.bold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("Dismiss"))
        }
        .hudPanel(padding: Theme.Spacing.s)
    }
}

extension View {
    /// Opaque dark bar so titles never sit on the video.
    func hudNavigationBar() -> some View {
        toolbarBackground(Color.hudPanel, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
