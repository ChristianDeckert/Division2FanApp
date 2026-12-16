import Foundation

/// A part of the loadout that holds one modifier at a time: one talent per weapon, one chest and
/// one backpack talent, one 4-piece gear set and one exotic armor piece.
public enum GearSlot: String, Codable, Sendable, CaseIterable {
    // Declared from the most to the least telling reason: a conflict over several slots names
    // the first one shared in this order (two exotic backpacks clash as exotic armor).
    case exoticArmor
    case gearSet
    case weaponTalent
    case chest
    case backpack
}

/// A selection that has to make way because it shares `slot` with another modifier.
public struct SlotConflict: Sendable, Hashable {
    public let selection: ModifierSelection
    public let definition: ModifierDefinition
    public let slot: GearSlot
}

extension ModifierCatalog {
    /// The selections that cannot be worn together with `variant` of `modifier`. A selection of
    /// `modifier` itself and entries it combines with never conflict. Selections missing from
    /// the catalog are left to `resolve`, which reports them.
    public func slotConflicts(
        of modifier: ModifierDefinition,
        variant: ModifierVariant,
        with selections: [ModifierSelection]
    ) -> [SlotConflict] {
        selections.compactMap { selection in
            guard selection.modifierID != modifier.id,
                  let other = definition(id: selection.modifierID),
                  let otherVariant = other.variant(id: selection.variantID),
                  !modifier.combines(with: other), !other.combines(with: modifier),
                  let slot = GearSlot.allCases.first(where: {
                      variant.occupies.contains($0) && otherVariant.occupies.contains($0)
                  })
            else { return nil }
            return SlotConflict(selection: selection, definition: other, slot: slot)
        }
    }

    /// Keeps the selections in order and drops each one that shares a slot with an earlier one.
    /// Selections missing from the catalog are kept for `resolve` to report.
    public func removingSlotConflicts(
        from selections: [ModifierSelection]
    ) -> (kept: [ModifierSelection], dropped: [SlotConflict]) {
        var kept: [ModifierSelection] = []
        var dropped: [SlotConflict] = []
        for selection in selections {
            if let definition = definition(id: selection.modifierID),
               let variant = definition.variant(id: selection.variantID),
               let conflict = slotConflicts(of: definition, variant: variant, with: kept).first {
                dropped.append(SlotConflict(selection: selection, definition: definition, slot: conflict.slot))
            } else {
                kept.append(selection)
            }
        }
        return (kept, dropped)
    }
}
