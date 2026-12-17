import AVFoundation
import DamageEngine
import OSLog
import PhotosUI
import SwiftUI
import VisionKit

/// The "Scan stats" button of the Weapon group.
struct ScanStatsButton: View {
    @State private var showsScan = false

    var body: some View {
        HUDChip(title: "Scan stats", subtitle: subtitle, systemImage: "text.viewfinder", accent: .shdOrange,
                isSelected: false) {
            showsScan = true
        }
        .accessibilityIdentifier("scanStats")
        .sheet(isPresented: $showsScan) {
            ScanStatsSheet()
        }
    }

    private var subtitle: LocalizedStringResource {
        if DataScannerViewController.isSupported {
            return "From a screenshot or the camera"
        }
        return "From a screenshot"
    }
}

/// Reads the Weapon Stats page from a screenshot or the camera and shows what it found. Nothing
/// changes until Apply is tapped, and then only the checked values.
struct ScanStatsSheet: View {
    private enum Status: Equatable {
        case idle
        case reading
        case failed(StatsScanFailure)
    }

    @Environment(CalculatorStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var status = Status.idle
    @State private var review: ScanReview?
    @State private var photoItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var applyCount = 0

    var body: some View {
        NavigationStack {
            List {
                sourceSection
                statusSection
                if let review {
                    ScanReviewSections(review: review, currentInput: store.input) { field, isChecked in
                        self.review?.setChecked(isChecked, for: field)
                    } onChoose: { field, value in
                        self.review?.choose(value, for: field)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.hudPanel)
            .hudSheetTitle("Scan stats")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        BarButtonLabel(title: "Cancel", systemImage: "xmark")
                    }
                    .accessibilityIdentifier("cancelScan")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        apply()
                    } label: {
                        BarButtonLabel(title: "Apply", systemImage: "checkmark", isProminent: true)
                    }
                    .disabled(review?.valuesToApply.isEmpty ?? true)
                    .accessibilityIdentifier("applyScan")
                }
            }
            .hudNavigationBar()
        }
        .presentationBackground(Color.hudPanel)
        .tint(Color.shdOrange)
        .task(id: photoItem) {
            if let photoItem {
                await read(photoItem)
            }
        }
        .task { showSampleForScreenTour() }
        .fullScreenCover(isPresented: $showsCamera) {
            LiveStatsScanner { lines in
                showsCamera = false
                show(lines)
            } onCancel: {
                showsCamera = false
            } onFailure: { failure in
                showsCamera = false
                fail(failure)
            }
        }
        .sensoryFeedback(.success, trigger: applyCount)
    }

    private var sourceSection: some View {
        Section {
            PhotosPicker(selection: $photoItem, matching: .images) {
                SourceLabel(title: "Choose a screenshot", systemImage: "photo.on.rectangle")
            }
            .accessibilityIdentifier("scanChoosePhoto")
            if DataScannerViewController.isSupported {
                Button {
                    Task { await startCamera() }
                } label: {
                    SourceLabel(title: "Scan with the camera", systemImage: "camera.viewfinder")
                }
                .accessibilityIdentifier("scanCamera")
            }
        } header: {
            SheetSectionHeader(title: "Weapon Stats page")
        } footer: {
            Text("Open the Weapon Stats page in game, outside of combat. You check every value before it is applied.")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.hudTextSecondary)
        }
        .listRowBackground(Color.white.opacity(0.06))
        .disabled(status == .reading)
    }

    @ViewBuilder
    private var statusSection: some View {
        switch status {
        case .idle:
            EmptyView()
        case .reading:
            Section {
                HStack(spacing: Theme.Spacing.s) {
                    ProgressView()
                    Text("Reading the text…")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                }
                .frame(minHeight: 44)
            }
            .listRowBackground(Color.white.opacity(0.06))
        case let .failed(failure):
            Section {
                Label { Text(failure.message) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudWarning)
                    .accessibilityIdentifier("scanError")
                if failure == .cameraDenied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Button {
                        openURL(settings)
                    } label: {
                        Text("Open Settings")
                            .font(.hudBody)
                            .frame(minHeight: 44)
                    }
                }
            }
            .listRowBackground(Color.white.opacity(0.06))
        }
    }

    private func read(_ item: PhotosPickerItem) async {
        // Picking the same photo again after a failure should read it again.
        defer { photoItem = nil }
        review = nil
        status = .reading
        let data: Data?
        do {
            data = try await item.loadTransferable(type: Data.self)
        } catch {
            StatsTextRecognizer.logger.error("The picked photo could not be loaded: \(error.localizedDescription, privacy: .public)")
            return fail(.unreadableImage)
        }
        guard let data else {
            StatsTextRecognizer.logger.error("The picked photo has no image data")
            return fail(.unreadableImage)
        }
        do {
            show(try await StatsTextRecognizer.lines(in: data))
        } catch {
            fail(error)
        }
    }

    private func startCamera() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else { return fail(.cameraDenied) }
        case .denied:
            return fail(.cameraDenied)
        case .restricted:
            return fail(.cameraRestricted)
        @unknown default:
            StatsTextRecognizer.logger.error("Unknown camera authorization status")
            return fail(.cameraUnavailable)
        }
        guard DataScannerViewController.isAvailable else {
            StatsTextRecognizer.logger.error("Live scanning is not available although camera access was granted")
            return fail(.cameraUnavailable)
        }
        status = .idle
        showsCamera = true
    }

    private func show(_ lines: [RecognizedLine]) {
        guard !lines.isEmpty else { return fail(.noText) }
        let scan = StatsTextParser.parse(lines)
        StatsTextRecognizer.logger.info("Scan read \(lines.count) lines and found \(scan.detections.count) values")
        guard !scan.detections.isEmpty else { return fail(.noValues) }
        status = .idle
        review = ScanReview(scan)
    }

    private func fail(_ failure: StatsScanFailure) {
        StatsTextRecognizer.logger.error("Scan failed: \(String(describing: failure), privacy: .public)")
        review = nil
        status = .failed(failure)
    }

    private func apply() {
        guard let review else { return }
        store.applyScannedValues(review.valuesToApply)
        applyCount += 1
        dismiss()
    }

    /// The screen tour has no screenshot of the stats page to pick, so it opens with a sample scan.
    private func showSampleForScreenTour() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-scanStatsSample") {
            show(StatsScanSample.lines)
        }
        #endif
    }
}

private struct SourceLabel: View {
    let title: LocalizedStringResource
    let systemImage: String

    var body: some View {
        Label {
            Text(title)
                .font(.hudBody)
                .foregroundStyle(Color.hudTextPrimary)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Color.shdOrange)
        }
        .frame(minHeight: 44)
    }
}
