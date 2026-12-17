import CoreGraphics
import DamageEngine
import Foundation

/// Turns the recognized text of a Weapon Stats screenshot or camera view into proposed values.
/// A value is only proposed when its label and number clearly belong together: on the same line,
/// or the number directly right of or below the label. Anything less clear comes with an issue.
nonisolated enum StatsTextParser {
    /// The fields the Weapon Stats page shows, in input order.
    static let fields: [InputField] = [
        .weaponDamage, .rpm, .magazineSize, .reloadSeconds, .critChance, .critDamage, .headshotDamage,
        .damageToArmor, .damageToHealth, .damageToTargetOutOfCover,
    ]

    static func parse(_ lines: [RecognizedLine]) -> StatsScan {
        let readLines = lines.map(ReadLine.init)
        var observations = readLines.flatMap(\.inlineObservations)
        let layout = LineLayout(readLines)
        observations += layout.pairedObservations
        if !observations.contains(where: { $0.field == .weaponDamage }), let largest = layout.largestNumber {
            observations.append(largest)
        }
        return StatsScan(merging: observations)
    }

    /// What `numbers`, found next to `label`, say about the stat it names.
    static func observations(label: String, numbers: [ScannedNumber]) -> [StatsObservation] {
        let labelSaysMilliseconds = StatLabel.mentionsMilliseconds(label)
        func values(for field: InputField) -> [Double] {
            var values: [Double] = []
            for value in numbers.flatMap({ $0.values(for: field, labelSaysMilliseconds: labelSaysMilliseconds) })
            where !values.contains(value) {
                values.append(value)
            }
            return values
        }

        switch StatLabel(label) {
        case let .field(field, isExact):
            let values = values(for: field)
            guard !values.isEmpty else { return [] }
            let issue: StatsScan.Issue? = values.count > 1 ? .severalValues : (isExact ? nil : .partlyReadableLabel)
            return [StatsObservation(field: field, values: values, issue: issue)]
        case let .unclear(fields):
            return fields.compactMap { field in
                let values = values(for: field)
                return values.isEmpty ? nil : StatsObservation(field: field, values: values, issue: .unclearLabel)
            }
        case .other:
            return []
        }
    }
}

/// A recognized line cut into labels and numbers.
nonisolated struct ReadLine {
    let box: CGRect?
    let segments: [LineSegment]

    init(_ line: RecognizedLine) {
        box = line.box
        segments = LineSegment.segments(of: line.text)
    }

    var labels: [String] {
        segments.compactMap { if case let .label(text) = $0 { text } else { nil } }
    }

    var numbers: [ScannedNumber] {
        segments.compactMap { if case let .number(number) = $0 { number } else { nil } }
    }

    /// A line of label text only, whose value may sit right of or below it.
    var isLabelOnly: Bool {
        !labels.isEmpty && numbers.isEmpty
    }

    /// The number of a line that holds one number and nothing else.
    var loneNumber: ScannedNumber? {
        labels.isEmpty && numbers.count == 1 ? numbers.first : nil
    }

    /// Labels paired with the number next to them. A line that starts with a number reads value
    /// first ("+6.0% Critical Hit Chance"), any other label first. When a value-first line has a
    /// spare number, a label between two numbers can't be told apart and gets both.
    var inlineObservations: [StatsObservation] {
        let isValueFirst = segments.first.map { if case .number = $0 { true } else { false } } ?? false
        let hasSpareNumber = numbers.count > labels.count
        var observations: [StatsObservation] = []
        for (index, segment) in segments.enumerated() {
            guard case let .label(text) = segment else { continue }
            let before = number(at: index - 1)
            let after = number(at: index + 1)
            let candidates: [ScannedNumber?] = if isValueFirst, hasSpareNumber, before != nil, after != nil {
                [before, after]
            } else {
                [isValueFirst ? before : after]
            }
            let numbers = candidates.compactMap(\.self)
            if !numbers.isEmpty {
                observations += StatsTextParser.observations(label: text, numbers: numbers)
            }
        }
        // "650 RPM" names its field through the unit.
        for number in numbers where number.unit == .rpm {
            let values = number.values(for: .rpm)
            if !values.isEmpty {
                observations.append(StatsObservation(field: .rpm, values: values, issue: values.count > 1 ? .severalValues : nil))
            }
        }
        return observations
    }

    private func number(at index: Int) -> ScannedNumber? {
        guard segments.indices.contains(index), case let .number(number) = segments[index] else { return nil }
        return number
    }
}

/// Pairs label-only lines with lone-number lines by position: first on the same row, then a
/// number directly below its label. A pair needs both sides to be each other's nearest match.
nonisolated struct LineLayout {
    nonisolated private struct Placed<Content> {
        let box: CGRect
        let content: Content
    }

    private let labels: [Placed<String>]
    private let values: [Placed<ScannedNumber>]
    private let pairs: [(label: Int, value: Int)]
    private let medianLineHeight: CGFloat?

    init(_ lines: [ReadLine]) {
        labels = lines.compactMap { line in
            guard let box = line.box, line.isLabelOnly else { return nil }
            return Placed(box: box, content: line.labels.joined(separator: " "))
        }
        values = lines.compactMap { line in
            guard let box = line.box, let number = line.loneNumber else { return nil }
            return Placed(box: box, content: number)
        }
        let heights = lines.compactMap { $0.box?.height }.sorted()
        medianLineHeight = heights.isEmpty ? nil : heights[heights.count / 2]

        let labelBoxes = labels.enumerated().map { (index: $0.offset, box: $0.element.box) }
        let valueBoxes = values.enumerated().map { (index: $0.offset, box: $0.element.box) }
        let rowPairs = Self.mutualNearest(labels: labelBoxes, values: valueBoxes,
                                          isCandidate: Self.isOnSameRow, distance: { $1.minX - $0.maxX })
        let columnPairs = Self.mutualNearest(
            labels: labelBoxes.filter { label in !rowPairs.contains { $0.label == label.index } },
            values: valueBoxes.filter { value in !rowPairs.contains { $0.value == value.index } },
            isCandidate: Self.isBelow, distance: { $1.minY - $0.maxY }
        )
        pairs = rowPairs + columnPairs
    }

    var pairedObservations: [StatsObservation] {
        pairs.flatMap { StatsTextParser.observations(label: labels[$0.label].content, numbers: [values[$0.value].content]) }
    }

    /// The weapon damage number when no label names it: a lone number much taller than the
    /// other lines. Never confident; several equally large numbers are all offered.
    var largestNumber: StatsObservation? {
        guard let medianLineHeight else { return nil }
        let claimed = Set(pairs.filter { StatLabel(labels[$0.label].content) != .other }.map(\.value))
        let candidates = values.indices
            .filter { !claimed.contains($0) && values[$0].content.unit == nil }
            .map { values[$0] }
            .filter { $0.content.values(for: .weaponDamage).count == 1 }
        guard let tallest = candidates.map(\.box.height).max(), tallest >= 1.5 * medianLineHeight else { return nil }
        var found: [Double] = []
        for candidate in candidates where candidate.box.height >= 0.85 * tallest {
            for value in candidate.content.values(for: .weaponDamage) where !found.contains(value) {
                found.append(value)
            }
        }
        return StatsObservation(field: .weaponDamage, values: found, issue: found.count > 1 ? .severalValues : .largestNumber)
    }

    /// Mostly the same height band, and the value starts right of the label.
    private static func isOnSameRow(_ label: CGRect, _ value: CGRect) -> Bool {
        let overlap = min(label.maxY, value.maxY) - max(label.minY, value.minY)
        return overlap >= 0.5 * min(label.height, value.height) && value.minX >= label.maxX - 0.5 * label.height
    }

    /// Starts just under the label and shares part of its width.
    private static func isBelow(_ label: CGRect, _ value: CGRect) -> Bool {
        let gap = value.minY - label.maxY
        let sharedWidth = min(label.maxX, value.maxX) - max(label.minX, value.minX)
        return gap >= -0.25 * label.height
            && gap <= 1.5 * max(label.height, value.height)
            && sharedWidth >= 0.3 * min(label.width, value.width)
    }

    private static func mutualNearest(
        labels: [(index: Int, box: CGRect)],
        values: [(index: Int, box: CGRect)],
        isCandidate: (CGRect, CGRect) -> Bool,
        distance: (CGRect, CGRect) -> CGFloat
    ) -> [(label: Int, value: Int)] {
        labels.compactMap { label in
            let value = values.filter { isCandidate(label.box, $0.box) }
                .min { distance(label.box, $0.box) < distance(label.box, $1.box) }
            guard let value else { return nil }
            let nearestLabel = labels.filter { isCandidate($0.box, value.box) }
                .min { distance($0.box, value.box) < distance($1.box, value.box) }
            guard nearestLabel?.index == label.index else { return nil }
            return (label.index, value.index)
        }
    }
}
