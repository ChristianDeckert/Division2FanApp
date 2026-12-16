import DamageEngine
import Foundation

struct CalculatorState: Codable, Equatable {
    static let currentVersion = 1

    var version = Self.currentVersion
    var input: DamageInput
    var selections: [ModifierSelection]
    var options: ModelOptions
    var selectedTarget: Target

    static let initial = CalculatorState(
        input: .example,
        selections: [],
        options: ModelOptions(),
        selectedTarget: .mixed
    )
}

protocol CalculatorStateStore {
    func load() throws -> CalculatorState?
    func save(_ state: CalculatorState) throws
}

struct UnsupportedStateVersionError: Error {
    let version: Int
}

final class UserDefaultsCalculatorStateStore: CalculatorStateStore {
    static let key = "calculatorState.v1"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() throws -> CalculatorState? {
        guard let data = defaults.data(forKey: Self.key) else { return nil }
        let state = try JSONDecoder().decode(CalculatorState.self, from: data)
        guard state.version == CalculatorState.currentVersion else {
            throw UnsupportedStateVersionError(version: state.version)
        }
        return state
    }

    func save(_ state: CalculatorState) throws {
        defaults.set(try JSONEncoder().encode(state), forKey: Self.key)
    }
}

final class InMemoryCalculatorStateStore: CalculatorStateStore {
    var state: CalculatorState?
    var loadError: (any Error)?

    init(state: CalculatorState? = nil, loadError: (any Error)? = nil) {
        self.state = state
        self.loadError = loadError
    }

    func load() throws -> CalculatorState? {
        if let loadError { throw loadError }
        return state
    }

    func save(_ state: CalculatorState) throws {
        self.state = state
    }
}
