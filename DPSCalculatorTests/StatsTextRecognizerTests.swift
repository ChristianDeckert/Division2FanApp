import DamageEngine
import Testing
import UIKit
@testable import DPSCalculator

@Suite("Stats text recognition")
struct StatsTextRecognizerTests {
    /// A stats page drawn white on black, labels left and values far right as in game.
    @MainActor
    private func renderedPage(_ rows: [(label: String, value: String)]) -> Data {
        let size = CGSize(width: 1200, height: 140 + CGFloat(rows.count) * 100)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 40, weight: .semibold), .foregroundColor: UIColor.white,
            ]
            for (index, row) in rows.enumerated() {
                let top = 70 + CGFloat(index) * 100
                NSString(string: row.label).draw(at: CGPoint(x: 60, y: top), withAttributes: attributes)
                NSString(string: row.value).draw(at: CGPoint(x: 900, y: top), withAttributes: attributes)
            }
        }
    }

    @MainActor
    @Test func readsARenderedStatsPageWithBoxesFromTheTopLeft() async throws {
        let data = renderedPage([("Critical Hit Chance", "30.0%"), ("Headshot Damage", "110.0%"), ("RPM", "650")])
        let lines = try await StatsTextRecognizer.lines(in: data)

        let firstValue = try #require(lines.first { $0.text.contains("30") }?.box)
        #expect(firstValue.minX > 800 && firstValue.minY < 140, "boxes are in pixels with the origin at the top left")
        let scan = StatsTextParser.parse(lines)
        #expect(scan.detections.filter(\.isConfident).map(\.field) == [.rpm, .critChance, .headshotDamage])
        #expect(scan.detections.map(\.values) == [[650], [30], [110]])
    }

    @Test func rejectsDataThatIsNoImage() async {
        await #expect(throws: StatsScanFailure.unreadableImage) {
            try await StatsTextRecognizer.lines(in: Data("not an image".utf8))
        }
    }
}
