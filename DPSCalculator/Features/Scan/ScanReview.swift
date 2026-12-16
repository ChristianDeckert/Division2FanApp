import DamageEngine
import Foundation

/// What the player picks from a scan before anything is applied. Only confident values start
/// checked; a field with several values needs one picked first.
nonisolated struct ScanReview: Equatable, Sendable {
    nonisolated struct Row: Identifiable, Equatable, Sendable {
        let detection: StatsScan.Detection
        private(set) var chosenValue: Double?
        fileprivate(set) var isChecked: Bool

        var id: InputField { detection.field }
        var field: InputField { detection.field }

        fileprivate init(_ detection: StatsScan.Detection) {
            self.detection = detection
            chosenValue = detection.values.count == 1 ? detection.values.first : nil
            isChecked = detection.isConfident && chosenValue != nil
        }

        fileprivate mutating func choose(_ value: Double) {
            guard detection.values.contains(value) else { return }
            chosenValue = value
            isChecked = true
        }
    }

    private(set) var rows: [Row]
    let undetectedFields: [InputField]

    init(_ scan: StatsScan) {
        rows = scan.detections.map(Row.init)
        undetectedFields = scan.undetectedFields
    }

    /// Checks or unchecks `field`; a field without a picked value can't be checked.
    mutating func setChecked(_ isChecked: Bool, for field: InputField) {
        guard let index = rows.firstIndex(where: { $0.field == field }) else { return }
        rows[index].isChecked = isChecked && rows[index].chosenValue != nil
    }

    /// Picks one of the values found for `field` and checks it.
    mutating func choose(_ value: Double, for field: InputField) {
        guard let index = rows.firstIndex(where: { $0.field == field }) else { return }
        rows[index].choose(value)
    }

    var valuesToApply: [InputField: Double] {
        var values: [InputField: Double] = [:]
        for row in rows where row.isChecked {
            values[row.field] = row.chosenValue
        }
        return values
    }
}
