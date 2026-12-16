import DamageEngine
import Foundation
@testable import DPSCalculator

extension InMemoryCalculatorStateStore {
    /// A saved document with `buildA` in slot A, or nothing saved when `buildA` is `nil`.
    convenience init(buildA: Build?) {
        self.init(document: buildA.map {
            BuildsDocument(builds: [.a: $0], selectedSlot: .a, selectedTarget: .mixed)
        })
    }
}
