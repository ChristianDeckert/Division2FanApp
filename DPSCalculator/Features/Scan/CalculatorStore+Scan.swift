import DamageEngine

extension CalculatorStore {
    /// Writes scanned values into the current build as one change; every other input stays.
    func applyScannedValues(_ values: [InputField: Double]) {
        guard !values.isEmpty else { return }
        var updated = input
        for (field, value) in values {
            updated[field] = value
        }
        input = updated
    }
}
