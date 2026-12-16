import DamageEngine
import Foundation

/// Turns a djtickle payload into importable builds, noting everything that does not map.
nonisolated struct DjtickleImport {
    let catalog: ModifierCatalog
    let weapons: WeaponCatalog

    /// djtickle's page mode and tab: screen state, not part of a build.
    private static let pageStateKeys: Set<String> = ["m", "t"]
    private static let knownKeys: Set<String> = ["b", "hs", "ac"]

    func candidates(from payload: [String: JSONValue]) throws(BuildImportError) -> [ImportCandidate] {
        guard let buildsValue = payload["b"], !buildsValue.isBlank else { throw .noBuilds }
        guard case let .object(builds) = buildsValue else { throw .unreadableData }
        guard !builds.isEmpty else { throw .noBuilds }

        var sharedNotes: [ImportNote] = []
        let scenario = DjtickleScenario(
            headshotRate: Self.percent(payload["hs"], field: .headshotRate, notes: &sharedNotes),
            accuracy: Self.percent(payload["ac"], field: .accuracy, notes: &sharedNotes)
        )
        let unknownKeys = payload.keys.filter { !Self.knownKeys.contains($0) && !Self.pageStateKeys.contains($0) }
        for key in unknownKeys.sorted() {
            if let value = payload[key], !value.isBlank {
                sharedNotes.append(.notImported(.unknownKey(key), value: value.displayText))
            }
        }

        var candidates: [ImportCandidate] = []
        for key in builds.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            guard case let .object(fields)? = builds[key] else { throw .unreadableData }
            var reader = DjtickleBuildReader(fields: fields, catalog: catalog, weapons: weapons)
            let build = reader.build(scenario: scenario)
            candidates.append(ImportCandidate(id: key, build: build, notes: reader.notes + sharedNotes))
        }
        return candidates
    }

    /// A percentage between 0 and 100; anything else is noted as not imported.
    static func percent(_ value: JSONValue?, field: DjtickleField, notes: inout [ImportNote]) -> Double? {
        guard let value, !value.isBlank else { return nil }
        if let number = value.number, (0...100).contains(number) { return number }
        notes.append(.notImported(.djtickle(field), value: value.displayText))
        return nil
    }
}

/// Headshot rate and accuracy saved for the whole page; a build's own values take precedence.
nonisolated struct DjtickleScenario {
    var headshotRate: Double?
    var accuracy: Double?
}

/// Compares names the way djtickle and the catalogs may spell them differently: case, accents,
/// apostrophes, "&" for "and" and spacing don't matter.
nonisolated struct NameKey: Hashable {
    let value: String

    init(_ name: String) {
        value = name.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "&", with: "and")
            .filter { $0.isLetter || $0.isNumber }
    }
}
