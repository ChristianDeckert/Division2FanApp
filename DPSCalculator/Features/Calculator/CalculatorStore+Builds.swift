import DamageEngine
import Foundation
import OSLog

extension CalculatorStore {
    struct RestoreNotice: Equatable {
        var stateWasReset = false
        var droppedModifierCount = 0
        /// Saved modifiers that shared a gear slot with an earlier one.
        var switchedOffModifiers: [String] = []
        /// Saved guns that are no longer in the gun list. Their values stay in the inputs.
        var unknownWeaponNames: [String] = []

        /// Whether saved builds were cleaned up and need saving again.
        var changedSavedBuilds: Bool {
            droppedModifierCount > 0 || !switchedOffModifiers.isEmpty || !unknownWeaponNames.isEmpty
        }
    }

    /// A modifier switched off because the one just chosen needs its gear slot.
    struct SlotReplacement: Hashable {
        let modifierName: String
        let slot: GearSlot
    }

    struct BuildSummary: Identifiable {
        let slot: BuildSlot
        let name: String?
        let outcome: Outcome

        var id: BuildSlot { slot }

        var report: DamageReport? {
            if case let .report(report) = outcome { return report }
            return nil
        }
    }

    /// Loads the saved builds and cleans each one up against the current catalogs.
    static func restore(
        from stateStore: any CalculatorStateStore,
        catalog: ModifierCatalog,
        weapons: WeaponCatalog,
        logger: Logger
    ) -> (document: BuildsDocument, notice: RestoreNotice?) {
        var document = BuildsDocument.initial
        var notice = RestoreNotice()
        do {
            if let saved = try stateStore.load() {
                document = saved
            }
        } catch {
            logger.error("Saved builds could not be restored: \(error.localizedDescription, privacy: .public)")
            notice.stateWasReset = true
        }

        for slot in BuildSlot.allCases {
            guard let build = document.builds[slot] else { continue }
            let (cleaned, cleanup) = build.cleaned(catalog: catalog, weapons: weapons)
            guard !cleanup.isEmpty else { continue }
            let ids = cleanup.unknownSelections.map { "\($0.modifierID)/\($0.variantID)" }
                + cleanup.switchedOff.map { "\($0.definition.id) (\($0.slot.rawValue))" }
            logger.error("""
                Cleaned up saved build \(slot.rawValue, privacy: .public): modifiers \
                \(ids.joined(separator: ", "), privacy: .public), gun \(cleanup.unknownWeaponName ?? "-", privacy: .public)
                """)
            notice.droppedModifierCount += cleanup.unknownSelections.count
            notice.switchedOffModifiers += cleanup.switchedOff.map(\.definition.name)
            if let name = cleanup.unknownWeaponName, !notice.unknownWeaponNames.contains(name) {
                notice.unknownWeaponNames.append(name)
            }
            document.builds[slot] = cleaned
        }
        return (document, notice == RestoreNotice() ? nil : notice)
    }

    // MARK: - Builds

    /// The build `slot` shows: the live inputs for the selected slot, the example build for an
    /// empty one.
    func build(in slot: BuildSlot) -> Build {
        slot == selectedSlot ? currentBuild : builds[slot] ?? .example
    }

    func isEmpty(_ slot: BuildSlot) -> Bool {
        builds[slot] == nil
    }

    var firstEmptySlot: BuildSlot? {
        BuildSlot.allCases.first(where: isEmpty)
    }

    /// The selected build and every other slot that holds a build, in slot order.
    func buildSummaries() -> [BuildSummary] {
        BuildSlot.allCases.compactMap { slot in
            guard slot == selectedSlot || !isEmpty(slot) else { return nil }
            let build = build(in: slot)
            return BuildSummary(slot: slot, name: build.name, outcome: evaluate(build))
        }
    }

    /// A link that imports the build in `slot`; `nil` when it could not be encoded.
    func shareURL(for slot: BuildSlot) -> URL? {
        do {
            return try BuildLink.url(for: build(in: slot))
        } catch {
            logger.error("Share link for build \(slot.rawValue, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    var importer: BuildImporter {
        BuildImporter(catalog: catalog, weapons: weapons)
    }

    // MARK: - Evaluation

    /// Selections for another weapon class stay selected (switching back restores them) but are
    /// left out of the calculation.
    func applicableModifiers(of build: Build) -> [ActiveModifier] {
        catalog.resolve(build.selections).active.filter { $0.definition.applies(to: build.input.weaponClass) }
    }

    func evaluate(_ build: Build) -> Outcome {
        do {
            let report = try DamageEngine.evaluate(build.input, modifiers: applicableModifiers(of: build),
                                                   options: build.options)
            return .report(report)
        } catch {
            return .invalid(error.issues)
        }
    }

    func isApplicable(_ modifier: ModifierDefinition) -> Bool {
        modifier.applies(to: input.weaponClass)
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

    // MARK: - Gun

    var selectedWeapon: Weapon? {
        input.weaponName.flatMap { weapons.weapon(named: $0, of: input.weaponClass) }
    }

    /// Base stats of the picked gun that were changed by hand afterwards.
    var editedWeaponFields: [InputField] {
        guard let selectedWeapon else { return [] }
        return selectedWeapon.editedFields(in: input)
    }
}
