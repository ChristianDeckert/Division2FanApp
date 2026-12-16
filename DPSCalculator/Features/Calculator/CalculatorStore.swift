import DamageEngine
import Foundation
import Observation
import OSLog

@Observable
final class CalculatorStore {
    enum Outcome {
        case report(DamageReport)
        case invalid([InputIssue])
    }

    let catalog: ModifierCatalog
    let weapons: WeaponCatalog
    private let stateStore: any CalculatorStateStore
    let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "calculator")
    private var saveTask: Task<Void, Never>?
    /// Set while a build is copied into the inputs, so loading it neither saves it into its slot
    /// nor recomputes once per property.
    @ObservationIgnored private var isLoadingBuild = false

    var input: DamageInput { didSet { buildChanged() } }
    private(set) var selections: [ModifierSelection] { didSet { buildChanged() } }
    var options: ModelOptions { didSet { buildChanged() } }
    var selectedTarget: Target { didSet { scheduleSave() } }
    /// Slots that hold a build. The selected slot may be empty: it then shows the example build
    /// and is only filled once something is changed.
    private(set) var builds: [BuildSlot: Build]
    private(set) var selectedSlot: BuildSlot

    private(set) var outcome: Outcome
    private(set) var activeModifiers: [ActiveModifier] = []
    var restoreNotice: RestoreNotice?
    /// What the last modifier switch or variant change switched off, shown in the Modifiers sheet.
    private(set) var slotReplacements: [SlotReplacement] = []

    init(catalog: ModifierCatalog, weapons: WeaponCatalog, stateStore: any CalculatorStateStore) {
        self.catalog = catalog
        self.weapons = weapons
        self.stateStore = stateStore

        let restored = Self.restore(from: stateStore, catalog: catalog, weapons: weapons, logger: logger)
        let document = restored.document
        let current = document.builds[document.selectedSlot] ?? .example
        builds = document.builds
        selectedSlot = document.selectedSlot
        input = current.input
        selections = current.selections
        options = current.options
        selectedTarget = document.selectedTarget
        restoreNotice = restored.notice
        outcome = .invalid([])
        recompute()
        // Save what was cleaned up so the notice does not come back on every launch.
        if restored.notice?.changedSavedBuilds == true {
            saveNow()
        }
    }

    var report: DamageReport? {
        if case let .report(report) = outcome { return report }
        return nil
    }

    var issues: [InputIssue] {
        if case let .invalid(issues) = outcome { return issues }
        return []
    }

    // MARK: - Modifiers

    func selection(for modifier: ModifierDefinition) -> ModifierSelection? {
        selections.first { $0.modifierID == modifier.id }
    }

    func isActive(_ modifier: ModifierDefinition) -> Bool {
        selection(for: modifier) != nil
    }

    func setActive(_ isActive: Bool, modifier: ModifierDefinition) {
        if isActive {
            guard selection(for: modifier) == nil else { return }
            let variant = modifier.defaultVariant
            select(ModifierSelection(modifierID: modifier.id, variantID: variant.id,
                                     stacks: modifier.initialStacks(for: variant)),
                   of: modifier, variant: variant)
        } else {
            selections.removeAll { $0.modifierID == modifier.id }
        }
    }

    func setVariant(_ variantID: String, for modifier: ModifierDefinition) {
        guard var selection = selection(for: modifier),
              let variant = modifier.variant(id: variantID) else { return }
        let previousMaximum = modifier.variant(id: selection.variantID)?.maxStacks ?? variant.maxStacks
        // A maxed-out 4-piece should become a maxed-out "+ chest", or the upgrade adds nothing.
        let wasAtMaximum = selection.stacks >= previousMaximum
        selection.variantID = variantID
        selection.stacks = wasAtMaximum ? variant.maxStacks : min(selection.stacks, variant.maxStacks)
        select(selection, of: modifier, variant: variant)
    }

    /// Modifiers that switching `modifier` on would switch off, because they share a gear slot.
    func modifiersReplaced(byActivating modifier: ModifierDefinition) -> [ModifierDefinition] {
        catalog.slotConflicts(of: modifier, variant: modifier.defaultVariant, with: selections).map(\.definition)
    }

    func dismissSlotReplacements() {
        slotReplacements = []
    }

    /// Adds or updates `selection` and switches off every modifier that shares a slot with it.
    private func select(_ selection: ModifierSelection, of modifier: ModifierDefinition, variant: ModifierVariant) {
        let conflicts = catalog.slotConflicts(of: modifier, variant: variant, with: selections)
        let replacedIDs = Set(conflicts.map(\.selection.modifierID))
        var updated = selections.filter { !replacedIDs.contains($0.modifierID) }
        if let index = updated.firstIndex(where: { $0.modifierID == modifier.id }) {
            updated[index] = selection
        } else {
            updated.append(selection)
        }
        selections = updated
        slotReplacements = conflicts.map { SlotReplacement(modifierName: $0.definition.name, slot: $0.slot) }
    }

    func setStacks(_ stacks: Int, for modifier: ModifierDefinition) {
        guard let index = selections.firstIndex(where: { $0.modifierID == modifier.id }) else { return }
        selections[index].stacks = stacks
    }

    func clearModifiers() {
        selections.removeAll()
        slotReplacements = []
    }

    // MARK: - Inputs

    func applyPreset(_ weaponClass: WeaponClass) {
        let profile = weaponClass.profile
        var updated = input
        updated.weaponClass = weaponClass
        updated.weaponName = nil
        updated.rpm = profile.rpm
        updated.magazineSize = profile.magazineSize
        updated.reloadSeconds = profile.reloadSeconds
        input = updated
    }

    /// Fills class, rate of fire, magazine and reload from `weapon`; other stats stay as entered.
    func applyWeapon(_ weapon: Weapon) {
        var updated = input
        updated.weaponClass = weapon.weaponClass
        updated.weaponName = weapon.name
        updated.rpm = weapon.rpm
        updated.magazineSize = weapon.magazineSize
        updated.reloadSeconds = weapon.reloadSeconds
        input = updated
    }

    func clearWeapon() {
        input.weaponName = nil
    }

    /// Empties the selected build and puts the target back to its default.
    func reset() {
        resetBuild(selectedSlot)
        selectedTarget = BuildsDocument.initial.selectedTarget
    }

    // MARK: - Builds

    var currentBuild: Build {
        Build(name: builds[selectedSlot]?.name, input: input, selections: selections, options: options)
    }

    func selectBuild(_ slot: BuildSlot) {
        guard slot != selectedSlot else { return }
        activate(slot)
    }

    func rename(_ slot: BuildSlot, to name: String) {
        var build = self.build(in: slot)
        build.name = Build.normalizedName(name)
        builds[slot] = build
        scheduleSave()
    }

    /// Copies `source` into `target`, replacing what `target` held, and switches to the copy.
    func duplicate(_ source: BuildSlot, into target: BuildSlot) {
        guard source != target else { return }
        builds[target] = build(in: source)
        activate(target)
    }

    /// Empties `slot`; when it is selected, the example build is shown again.
    func resetBuild(_ slot: BuildSlot) {
        builds[slot] = nil
        if slot == selectedSlot {
            load(.example)
        }
        scheduleSave()
    }

    /// Puts `build` into `slot`, replacing what it held, and switches to it.
    func importBuild(_ build: Build, into slot: BuildSlot) {
        builds[slot] = build
        activate(slot)
    }

    private func activate(_ slot: BuildSlot) {
        selectedSlot = slot
        load(builds[slot] ?? .example)
        scheduleSave()
    }

    private func load(_ build: Build) {
        isLoadingBuild = true
        input = build.input
        selections = build.selections
        options = build.options
        isLoadingBuild = false
        slotReplacements = []
        recompute()
    }

    // MARK: - Evaluation and saving

    private func buildChanged() {
        guard !isLoadingBuild else { return }
        builds[selectedSlot] = currentBuild
        recompute()
        scheduleSave()
    }

    private func recompute() {
        let build = currentBuild
        activeModifiers = applicableModifiers(of: build)
        do {
            outcome = .report(try DamageEngine.evaluate(build.input, modifiers: activeModifiers, options: build.options))
        } catch {
            outcome = .invalid(error.issues)
        }
    }

    private var document: BuildsDocument {
        BuildsDocument(builds: builds, selectedSlot: selectedSlot, selectedTarget: selectedTarget)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        saveTask?.cancel()
        do {
            try stateStore.save(document)
        } catch {
            logger.error("Saving the builds failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
