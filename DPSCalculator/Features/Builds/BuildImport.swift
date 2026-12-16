import DamageEngine
import Foundation
import OSLog

nonisolated enum BuildImportError: Error, Equatable, Sendable {
    /// Neither a share link of this app nor a djtickle calculator link.
    case notALink
    /// The link's data is cut off or damaged.
    case unreadableData
    /// A share link from a newer app version.
    case newerVersion
    /// A djtickle link without builds.
    case noBuilds
}

nonisolated enum ImportSource: Sendable {
    case shareLink
    case djtickle
}

/// One build found in a link, ready to import as it is.
nonisolated struct ImportCandidate: Identifiable, Hashable, Sendable {
    /// The djtickle build key ("A", "B", …), or `shareLinkID` for a share link.
    let id: String
    let build: Build
    /// What did not come across as it was, in the order it was found.
    let notes: [ImportNote]

    static let shareLinkID = "link"
}

nonisolated struct BuildImport: Sendable {
    let source: ImportSource
    let candidates: [ImportCandidate]
}

nonisolated enum ImportNote: Hashable, Sendable {
    /// Something in the link this app has no place for or does not know.
    case notImported(ImportField, value: String)
    /// The exotic gun was imported, but the catalog has no modifier for its talent.
    case exoticTalentUnavailable(gunName: String)
    /// A stat the link does not hold; `value` was used instead.
    case missingStat(InputField, value: Double)
    /// No known weapon class in the link; assault rifle was used.
    case missingWeaponClass
    /// The link asks for a version of `modifierName` that the catalog does not have.
    case variantUnavailable(modifierName: String, ImportVariant)
    /// Switched off because an earlier modifier of the build uses the same gear slot.
    case switchedOff(modifierName: String, slot: GearSlot)
    /// djtickle saves whether its target is out of cover; here the target is picked in the calculator.
    case targetOutOfCover(Bool)

    var isNotImported: Bool {
        switch self {
        case .notImported, .exoticTalentUnavailable: true
        case .missingStat, .missingWeaponClass, .variantUnavailable, .switchedOff, .targetOutOfCover: false
        }
    }
}

nonisolated enum ImportField: Hashable, Sendable {
    case djtickle(DjtickleField)
    case unknownKey(String)
    case modifier
    case gun
}

nonisolated enum ImportVariant: Hashable, Sendable {
    case perfect
    case gearSetChest
    case gearSetBackpack
}

/// Reads a pasted or opened link: a share link of this app or a djtickle calculator link.
nonisolated struct BuildImporter {
    static let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "import")

    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    /// `text` may hold more than the link, e.g. the whole message the link was shared in.
    func parse(_ text: String) throws(BuildImportError) -> BuildImport {
        let tokens = text.split(whereSeparator: \.isWhitespace).map(String.init)
        if let token = tokens.first(where: { $0.lowercased().hasPrefix(BuildLink.scheme + ":") }) {
            guard let url = URL(string: token) else { throw .unreadableData }
            let (build, cleanup) = try BuildLink.build(from: url).cleaned(catalog: catalog, weapons: weapons)
            let candidate = ImportCandidate(id: ImportCandidate.shareLinkID, build: build, notes: cleanup.notes)
            return BuildImport(source: .shareLink, candidates: [candidate])
        }
        if let token = tokens.first(where: DjtickleLink.containsPayload) {
            let payload = try DjtickleLink.payload(from: token)
            let candidates = try DjtickleImport(catalog: catalog, weapons: weapons).candidates(from: payload)
            return BuildImport(source: .djtickle, candidates: candidates)
        }
        throw .notALink
    }
}

extension BuildCleanup {
    nonisolated var notes: [ImportNote] {
        var notes = unknownSelections.map { ImportNote.notImported(.modifier, value: $0.modifierID) }
        notes += switchedOff.map { .switchedOff(modifierName: $0.definition.name, slot: $0.slot) }
        if let unknownWeaponName {
            notes.append(.notImported(.gun, value: unknownWeaponName))
        }
        return notes
    }
}
