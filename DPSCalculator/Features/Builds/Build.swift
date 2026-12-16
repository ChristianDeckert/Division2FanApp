import DamageEngine
import Foundation

/// One of the four build slots of the calculator.
nonisolated enum BuildSlot: String, Codable, CodingKeyRepresentable, CaseIterable, Identifiable, Sendable {
    // swiftlint:disable identifier_name
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    // swiftlint:enable identifier_name

    var id: String { rawValue }
}

/// A full calculator setup with an optional name given by the player. The target is not part of
/// a build: it stays the same when switching builds.
nonisolated struct Build: Codable, Hashable, Sendable {
    var name: String?
    var input: DamageInput
    var selections: [ModifierSelection]
    var options: ModelOptions

    static let example = Build(name: nil, input: .example, selections: [], options: ModelOptions())

    /// Trimmed; an empty name means no name.
    static func normalizedName(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

/// What the app saves under `calculatorBuilds.v2`.
nonisolated struct BuildsDocument: Codable, Equatable, Sendable {
    static let currentVersion = 2

    var version = Self.currentVersion
    /// Slots that hold a build. A missing slot is empty and shows the example build until edited.
    var builds: [BuildSlot: Build]
    var selectedSlot: BuildSlot
    var selectedTarget: Target

    static let initial = BuildsDocument(builds: [:], selectedSlot: .a, selectedTarget: .mixed)

    /// Builds 11 and 12 kept a single calculator state; it becomes build A.
    init(migrating legacy: CalculatorState) {
        builds = [.a: Build(name: nil, input: legacy.input, selections: legacy.selections, options: legacy.options)]
        selectedSlot = .a
        selectedTarget = legacy.selectedTarget
    }

    init(builds: [BuildSlot: Build], selectedSlot: BuildSlot, selectedTarget: Target) {
        self.builds = builds
        self.selectedSlot = selectedSlot
        self.selectedTarget = selectedTarget
    }
}

/// What a saved or imported build lost because the catalogs changed or its modifiers share a
/// gear slot.
nonisolated struct BuildCleanup: Hashable, Sendable {
    var unknownSelections: [ModifierSelection] = []
    var switchedOff: [SlotConflict] = []
    /// A gun that is not in the gun list. Its values stay in the inputs.
    var unknownWeaponName: String?

    var isEmpty: Bool {
        unknownSelections.isEmpty && switchedOff.isEmpty && unknownWeaponName == nil
    }
}

extension Build {
    /// Drops modifiers missing from the catalog, modifiers that share a gear slot with an earlier
    /// one, and a gun missing from the gun list.
    nonisolated func cleaned(catalog: ModifierCatalog, weapons: WeaponCatalog) -> (build: Build, cleanup: BuildCleanup) {
        var build = self
        var cleanup = BuildCleanup()

        let resolution = catalog.resolve(build.selections)
        cleanup.unknownSelections = resolution.unknown
        build.selections.removeAll { resolution.unknown.contains($0) }

        let slotCheck = catalog.removingSlotConflicts(from: build.selections)
        cleanup.switchedOff = slotCheck.dropped
        build.selections = slotCheck.kept

        if let name = build.input.weaponName, weapons.weapon(named: name, of: build.input.weaponClass) == nil {
            cleanup.unknownWeaponName = name
            build.input.weaponName = nil
        }
        return (build, cleanup)
    }
}
