import CoreGraphics
import DamageEngine
import Foundation

/// One line of recognized text.
nonisolated struct RecognizedLine: Hashable, Sendable {
    let text: String
    /// Where the line is: top-left origin, y growing downwards, the same unit on both axes for
    /// every line of one scan. `nil` when the source gives no position.
    let box: CGRect?

    init(_ text: String, box: CGRect? = nil) {
        self.text = text
        self.box = box
    }

    /// Splits a recognized block of several lines into one line each, sharing `box` evenly from
    /// top to bottom.
    static func lines(in transcript: String, box: CGRect?) -> [RecognizedLine] {
        let texts = transcript.components(separatedBy: .newlines)
        let sliceHeight = (box?.height ?? 0) / CGFloat(max(texts.count, 1))
        return texts.enumerated().compactMap { index, text in
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            let slice = box.map {
                CGRect(x: $0.minX, y: $0.minY + CGFloat(index) * sliceHeight, width: $0.width, height: sliceHeight)
            }
            return RecognizedLine(text, box: slice)
        }
    }
}

/// What a scan of the Weapon Stats page found, per field.
nonisolated struct StatsScan: Equatable, Sendable {
    /// Why a detected value is not taken over without a look.
    nonisolated enum Issue: Hashable, Sendable {
        /// The label was only partly readable.
        case partlyReadableLabel
        /// The label could belong to another stat too, e.g. two labels that ran together.
        case unclearLabel
        /// No label next to it: the largest number on the page, where weapon damage usually is.
        case largestNumber
        /// More than one value was found for the field.
        case severalValues
    }

    nonisolated struct Detection: Equatable, Sendable {
        let field: InputField
        /// The distinct values found, in reading order.
        let values: [Double]
        let issue: Issue?

        var isConfident: Bool { issue == nil }
    }

    /// In `StatsTextParser.fields` order.
    let detections: [Detection]

    var undetectedFields: [InputField] {
        StatsTextParser.fields.filter { field in !detections.contains { $0.field == field } }
    }
}

/// A value read next to a label, before the readings of all lines are merged per field.
nonisolated struct StatsObservation: Equatable, Sendable {
    let field: InputField
    let values: [Double]
    let issue: StatsScan.Issue?
}

nonisolated extension StatsScan {
    init(merging observations: [StatsObservation]) {
        detections = StatsTextParser.fields.compactMap { field in
            let found = observations.filter { $0.field == field }
            guard !found.isEmpty else { return nil }
            var values: [Double] = []
            for value in found.flatMap(\.values) where !values.contains(value) {
                values.append(value)
            }
            let issue: Issue?
            if values.count > 1 {
                issue = .severalValues
            } else if found.contains(where: { $0.issue == nil }) {
                issue = nil
            } else {
                issue = found.compactMap(\.issue).first
            }
            return Detection(field: field, values: values, issue: issue)
        }
    }
}
