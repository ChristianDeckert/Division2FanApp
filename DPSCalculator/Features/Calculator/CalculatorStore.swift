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

    struct RestoreNotice: Equatable {
        var stateWasReset = false
        var droppedModifierCount = 0
        /// Saved modifiers that shared a gear slot with an earlier one.
        var switchedOffModifiers: [String] = []
        /// A saved gun that is no longer in the gun list. Its values stay in the inputs.
        var unknownWeaponName: String?
    }

    /// A modifier switched off because the one just chosen needs its gear slot.
    struct SlotReplacement: Hashable {
        let modifierName: String
        let slot: GearSlot
    }

    let catalog: ModifierCatalog
    let weapons: WeaponCatalog
    private let stateStore: any CalculatorStateStore
    private let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "calculator")
    private var saveTask: Task<Void, Never>?

    var input: DamageInput { didSet { stateChanged() } }
    private(set) var selections: [ModifierSelection] { didSet { stateChanged() } }
    var options: ModelOptions { didSet { stateChanged() } }
    var selectedTarget: Target { didSet { scheduleSave() } }

    private(set) var outcome: Outcome
    private(set) var activeModifiers: [ActiveModifier] = []
    var restoreNotice: RestoreNotice?
    /// What the last modifier switch or variant change switched off, shown in the Modifiers sheet.
    private(set) var slotReplacements: [SlotReplacement] = []

    init(catalog: ModifierCatalog, weapons: WeaponCatalog, stateStore: any CalculatorStateStore) {
        self.catalog = catalog
        self.weapons = weapons
        self.stateStore = stateStore

        var state = CalculatorState.initial
        var notice = RestoreNotice()
        do {
            if let saved = try stateStore.load() {
                state = saved
            }
        } catch {
            logger.error("Saved calculator state could not be restored: \(error.localizedDescription, privacy: .public)")
            notice.stateWasReset = true
        }

        let resolution = catalog.resolve(state.selections)
        if !resolution.unknown.isEmpty {
            let ids = resolution.unknown.map { "\($0.modifierID)/\($0.variantID)" }.joined(separator: ", ")
            logger.error("Dropped saved modifiers missing from the catalog: \(ids, privacy: .public)")
            notice.droppedModifierCount = resolution.unknown.count
            state.selections.removeAll { selection in resolution.unknown.contains(selection) }
        }

        // Builds 11 and 12 let any modifiers be combined.
        let slotCheck = catalog.removingSlotConflicts(from: state.selections)
        if !slotCheck.dropped.isEmpty {
            let ids = slotCheck.dropped.map { "\($0.definition.id) (\($0.slot.rawValue))" }.joined(separator: ", ")
            logger.error("Switched off saved modifiers that share a gear slot: \(ids, privacy: .public)")
            notice.switchedOffModifiers = slotCheck.dropped.map(\.definition.name)
            state.selections = slotCheck.kept
        }

        if let name = state.input.weaponName, weapons.weapon(named: name, of: state.input.weaponClass) == nil {
            logger.error("Saved gun \(name, privacy: .public) is not in the gun list")
            notice.unknownWeaponName = name
            state.input.weaponName = nil
        }

        input = state.input
        selections = state.selections
        options = state.options
        selectedTarget = state.selectedTarget
        restoreNotice = notice == RestoreNotice() ? nil : notice
        outcome = .invalid([])
        recompute()
        // Save what was cleaned up so the notice does not come back on every launch.
        if notice.droppedModifierCount > 0 || !notice.switchedOffModifiers.isEmpty || notice.unknownWeaponName != nil {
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

    /// Selections for another weapon class stay selected (switching back restores them) but
    /// are left out of the calculation.
    func isApplicable(_ modifier: ModifierDefinition) -> Bool {
        modifier.applies(to: input.weaponClass)
    }

    func setStacks(_ stacks: Int, for modifier: ModifierDefinition) {
        guard let index = selections.firstIndex(where: { $0.modifierID == modifier.id }) else { return }
        selections[index].stacks = stacks
    }

    func clearModifiers() {
        selections.removeAll()
        slotReplacements = []
    }

    /// Relative change of the selected target's sustained DPS if `modifier` were switched on,
    /// including switching off what shares its gear slot (or, when already on, how much it
    /// currently contributes).
    func dpsGain(of modifier: ModifierDefinition) -> Double? {
        guard case let .report(current) = outcome, isApplicable(modifier) else { return nil }
        let others = activeModifiers.filter { $0.definition.id != modifier.id }
        do {
            let without: DamageReport
            let with: DamageReport
            if isActive(modifier) {
                without = try DamageEngine.evaluate(input, modifiers: others, options: options)
                with = current
            } else {
                let variant = modifier.defaultVariant
                let added = ActiveModifier(definition: modifier, variant: variant,
                                           stacks: modifier.initialStacks(for: variant))
                let replacedIDs = Set(modifiersReplaced(byActivating: modifier).map(\.id))
                let kept = others.filter { !replacedIDs.contains($0.definition.id) }
                without = current
                with = try DamageEngine.evaluate(input, modifiers: kept + [added], options: options)
            }
            let before = without[selectedTarget].sustainedDPS
            guard before > 0 else { return nil }
            return with[selectedTarget].sustainedDPS / before - 1
        } catch {
            logger.error("DPS gain for \(modifier.id, privacy: .public) failed: \(error.issues.count) input issues")
            return nil
        }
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

    var selectedWeapon: Weapon? {
        input.weaponName.flatMap { weapons.weapon(named: $0, of: input.weaponClass) }
    }

    /// Base stats of the picked gun that were changed by hand afterwards.
    var editedWeaponFields: [InputField] {
        guard let selectedWeapon else { return [] }
        return selectedWeapon.editedFields(in: input)
    }

    func reset() {
        let initial = CalculatorState.initial
        input = initial.input
        selections = initial.selections
        options = initial.options
        selectedTarget = initial.selectedTarget
        slotReplacements = []
    }

    // MARK: - Evaluation and saving

    private func stateChanged() {
        recompute()
        scheduleSave()
    }

    private func recompute() {
        activeModifiers = catalog.resolve(selections).active.filter { $0.definition.applies(to: input.weaponClass) }
        do {
            outcome = .report(try DamageEngine.evaluate(input, modifiers: activeModifiers, options: options))
        } catch {
            outcome = .invalid(error.issues)
        }
    }

    private var state: CalculatorState {
        CalculatorState(input: input, selections: selections, options: options, selectedTarget: selectedTarget)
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
            try stateStore.save(state)
        } catch {
            logger.error("Saving calculator state failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
