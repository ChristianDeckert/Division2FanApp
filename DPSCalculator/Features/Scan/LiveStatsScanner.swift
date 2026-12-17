import OSLog
import SwiftUI
import VisionKit

/// The camera view for scanning the Weapon Stats page live. Collects the text in view and shows
/// how many values it already reads; Review hands the text to the review sheet.
struct LiveStatsScanner: View {
    let onReview: ([RecognizedLine]) -> Void
    let onCancel: () -> Void
    let onFailure: (StatsScanFailure) -> Void

    @State private var lines: [RecognizedLine] = []

    var body: some View {
        let foundCount = StatsTextParser.parse(lines).detections.count
        DataScannerView(onChange: { lines = $0 }, onFailure: onFailure)
            .ignoresSafeArea()
            .background(Color.black)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Point the camera at the Weapon Stats page.")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                    Text("Values found: \(foundCount) of \(StatsTextParser.fields.count)")
                        .font(.hudCaption)
                        .foregroundStyle(Color.hudTextSecondary)
                        .contentTransition(.numericText(value: Double(foundCount)))
                    HStack(spacing: Theme.Spacing.s) {
                        Button(action: onCancel) {
                            Text("Cancel")
                                .font(.hudLabel)
                                .foregroundStyle(Color.hudTextPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .hudGlass()
                        }
                        .buttonStyle(.plain)
                        Button {
                            onReview(lines)
                        } label: {
                            Text("Review")
                                .font(.hudLabel)
                                .foregroundStyle(Color.black)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.shdOrange, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                        }
                        .buttonStyle(.plain)
                        .disabled(foundCount == 0)
                        .opacity(foundCount == 0 ? 0.5 : 1)
                    }
                }
                .hudPanel()
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.bottom, Theme.Spacing.xs)
            }
    }
}

private struct DataScannerView: UIViewControllerRepresentable {
    let onChange: ([RecognizedLine]) -> Void
    let onFailure: (StatsScanFailure) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChange: onChange, onFailure: onFailure)
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text(languages: ["en-US", "de-DE"])],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        context.coordinator.onChange = onChange
        context.coordinator.onFailure = onFailure
        guard !context.coordinator.didStart else { return }
        context.coordinator.didStart = true
        do {
            try scanner.startScanning()
        } catch {
            let failure = Coordinator.failure(for: error)
            StatsTextRecognizer.logger.error("Live scanning could not start: \(String(describing: error), privacy: .public)")
            let coordinator = context.coordinator
            // Not during the view update that is running now.
            Task { coordinator.onFailure(failure) }
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    final class Coordinator: DataScannerViewControllerDelegate {
        var onChange: ([RecognizedLine]) -> Void
        var onFailure: (StatsScanFailure) -> Void
        var didStart = false

        init(onChange: @escaping ([RecognizedLine]) -> Void, onFailure: @escaping (StatsScanFailure) -> Void) {
            self.onChange = onChange
            self.onFailure = onFailure
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            onChange(Self.lines(from: allItems))
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            onChange(Self.lines(from: allItems))
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            onChange(Self.lines(from: allItems))
        }

        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            StatsTextRecognizer.logger.error("Live scanning became unavailable: \(String(describing: error), privacy: .public)")
            onFailure(Self.failure(for: error))
        }

        static func failure(for error: any Error) -> StatsScanFailure {
            switch error as? DataScannerViewController.ScanningUnavailable {
            case .cameraRestricted: .cameraRestricted
            default: .cameraUnavailable
            }
        }

        /// The scanner's bounds are in view points with the origin at the top left.
        static func lines(from items: [RecognizedItem]) -> [RecognizedLine] {
            items.flatMap { item -> [RecognizedLine] in
                guard case let .text(text) = item else { return [] }
                let corners = [text.bounds.topLeft, text.bounds.topRight, text.bounds.bottomRight, text.bounds.bottomLeft]
                let horizontal = corners.map(\.x)
                let vertical = corners.map(\.y)
                guard let minX = horizontal.min(), let maxX = horizontal.max(),
                      let minY = vertical.min(), let maxY = vertical.max() else { return [] }
                let box = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
                return RecognizedLine.lines(in: text.transcript, box: box)
            }
        }
    }
}
