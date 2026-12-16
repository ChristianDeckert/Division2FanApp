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
        let stateWasReset: Bool
        let droppedModifierCount: Int
    }

    let catalog: ModifierCatalog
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

    init(catalog: ModifierCatalog, stateStore: any CalculatorStateStore) {
        self.catalog = catalog
        self.stateStore = stateStore

        var state = CalculatorState.initial
        var notice: RestoreNotice?
        do {
            if let saved = try stateStore.load() {
                state = saved
            }
        } catch {
            logger.error("Saved calculator state could not be restored: \(error.localizedDescription, privacy: .public)")
            notice = RestoreNotice(stateWasReset: true, droppedModifierCount: 0)
        }

        let resolution = catalog.resolve(state.selections)
        if !resolution.unknown.isEmpty {
            let ids = resolution.unknown.map { "\($0.modifierID)/\($0.variantID)" }.joined(separator: ", ")
            logger.error("Dropped saved modifiers missing from the catalog: \(ids, privacy: .public)")
            notice = RestoreNotice(stateWasReset: notice?.stateWasReset ?? false,
                                   droppedModifierCount: resolution.unknown.count)
            state.selections.removeAll { selection in resolution.unknown.contains(selection) }
        }

        input = state.input
        selections = state.selections
        options = state.options
        selectedTarget = state.selectedTarget
        restoreNotice = notice
        outcome = .invalid([])
        recompute()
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
            selections.append(ModifierSelection(modifierID: modifier.id, variantID: variant.id,
                                                stacks: modifier.initialStacks(for: variant)))
        } else {
            selections.removeAll { $0.modifierID == modifier.id }
        }
    }

    func setVariant(_ variantID: String, for modifier: ModifierDefinition) {
        guard let index = selections.firstIndex(where: { $0.modifierID == modifier.id }),
              let variant = modifier.variant(id: variantID) else { return }
        var selection = selections[index]
        let previousMaximum = modifier.variant(id: selection.variantID)?.maxStacks ?? variant.maxStacks
        // A maxed-out 4-piece should become a maxed-out "+ chest", or the upgrade adds nothing.
        let wasAtMaximum = selection.stacks >= previousMaximum
        selection.variantID = variantID
        selection.stacks = wasAtMaximum ? variant.maxStacks : min(selection.stacks, variant.maxStacks)
        selections[index] = selection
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
    }

    /// Relative change of the selected target's sustained DPS if `modifier` were switched on
    /// (or, when already on, how much it currently contributes).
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
                without = current
                with = try DamageEngine.evaluate(input, modifiers: others + [added], options: options)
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
        updated.rpm = profile.rpm
        updated.magazineSize = profile.magazineSize
        updated.reloadSeconds = profile.reloadSeconds
        input = updated
    }

    func reset() {
        let initial = CalculatorState.initial
        input = initial.input
        selections = initial.selections
        options = initial.options
        selectedTarget = initial.selectedTarget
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
