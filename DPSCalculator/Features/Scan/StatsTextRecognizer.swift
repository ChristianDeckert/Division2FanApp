import ImageIO
import OSLog
import UIKit
import Vision

nonisolated enum StatsScanFailure: Error, Hashable, Sendable {
    case unreadableImage
    case recognitionFailed
    case noText
    case noValues
    case cameraDenied
    case cameraRestricted
    case cameraUnavailable
}

/// Reads the text of a Weapon Stats screenshot or photo with Vision.
nonisolated enum StatsTextRecognizer {
    static let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "scan")

    /// Every line of text in the image, positioned in the upright image's pixels.
    @concurrent
    static func lines(in imageData: Data) async throws(StatsScanFailure) -> [RecognizedLine] {
        guard let image = UIImage(data: imageData), let cgImage = image.cgImage,
              let orientation = CGImagePropertyOrientation(image.imageOrientation) else {
            logger.error("The picked image could not be decoded (\(imageData.count) bytes)")
            throw .unreadableImage
        }
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = [Locale.Language(identifier: "en-US"), Locale.Language(identifier: "de-DE")]
        request.customWords = customWords
        let observations: [RecognizedTextObservation]
        do {
            observations = try await request.perform(on: cgImage, orientation: orientation)
        } catch {
            logger.error("Text recognition failed: \(error.localizedDescription, privacy: .public)")
            throw .recognitionFailed
        }
        return observations.compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return RecognizedLine(text, box: observation.boundingBox.toImageCoordinates(image.size, origin: .upperLeft))
        }
    }

    /// Long German labels that language correction would otherwise "fix" into other words.
    private static let customWords = [
        "Waffenschaden", "Trefferchance", "Trefferschaden", "Kopfschussschaden", "Rüstung", "Gesundheit",
        "Deckung", "Feuerrate", "Magazingröße", "Nachladezeit",
    ]
}

private extension CGImagePropertyOrientation {
    nonisolated init?(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: return nil
        }
    }
}
