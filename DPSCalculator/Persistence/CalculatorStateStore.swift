import DamageEngine
import Foundation

/// The single calculator state builds 11 and 12 saved under `calculatorState.v1`. Only read to
/// migrate it into build A.
nonisolated struct CalculatorState: Decodable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let input: DamageInput
    let selections: [ModifierSelection]
    let options: ModelOptions
    let selectedTarget: Target
}

protocol CalculatorStateStore {
    func load() throws -> BuildsDocument?
    func save(_ document: BuildsDocument) throws
}

struct UnsupportedStateVersionError: Error {
    let version: Int
}

final class UserDefaultsCalculatorStateStore: CalculatorStateStore {
    static let key = "calculatorBuilds.v2"
    /// Builds 11 and 12 saved here. Migrated into build A as long as there is no v2 document, and
    /// left in place so an older build still finds its state.
    static let legacyKey = "calculatorState.v1"
    /// A document that could not be read is copied here before `load()` throws, so saving the
    /// reset state can't destroy builds that, for example, a newer app version wrote.
    static let unreadableKey = "calculatorBuilds.v2.unreadable"

    private struct VersionProbe: Decodable {
        let version: Int
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() throws -> BuildsDocument? {
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey: Self.key) {
            do {
                let version = try decoder.decode(VersionProbe.self, from: data).version
                guard version == BuildsDocument.currentVersion else {
                    throw UnsupportedStateVersionError(version: version)
                }
                return try decoder.decode(BuildsDocument.self, from: data)
            } catch {
                defaults.set(data, forKey: Self.unreadableKey)
                throw error
            }
        }
        guard let legacyData = defaults.data(forKey: Self.legacyKey) else { return nil }
        let legacy = try decoder.decode(CalculatorState.self, from: legacyData)
        guard legacy.version == CalculatorState.currentVersion else {
            throw UnsupportedStateVersionError(version: legacy.version)
        }
        return BuildsDocument(migrating: legacy)
    }

    func save(_ document: BuildsDocument) throws {
        defaults.set(try JSONEncoder().encode(document), forKey: Self.key)
    }
}

final class InMemoryCalculatorStateStore: CalculatorStateStore {
    var document: BuildsDocument?
    var loadError: (any Error)?

    init(document: BuildsDocument? = nil, loadError: (any Error)? = nil) {
        self.document = document
        self.loadError = loadError
    }

    func load() throws -> BuildsDocument? {
        if let loadError { throw loadError }
        return document
    }

    func save(_ document: BuildsDocument) throws {
        self.document = document
    }
}
