import SwiftUI

struct AppRootView: View {
    let launch: AppLaunch
    let video: BackgroundVideoController
    let audio: AudioService
    let launchReveal: LaunchReveal

    @AppStorage(SettingsKey.recentVideo) private var recentVideo: String?
    @AppStorage(SettingsKey.videoEnabled) private var videoEnabled = true
    @AppStorage(SettingsKey.soundtrackEnabled) private var soundtrackEnabled = true
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    var body: some View {
        Group {
            switch launch {
            case let .ready(store):
                AppTabView()
                    .environment(store)
                    .environment(audio)
                    .environment(video)
                    .environment(launchReveal)
            case let .failed(message):
                ZStack {
                    VideoBackdrop(controller: video, isEnabled: videoEnabled)
                    ContentUnavailableView {
                        Label { Text("Modifier data could not be loaded") } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                        }
                    } description: {
                        Text(verbatim: message)
                    }
                }
            }
        }
        .task {
            startVideo()
            startSoundtrack()
            startReveal()
        }
        .onChange(of: scenePhase) { _, phase in
            updatePlayback()
            if phase != .active, case let .ready(store) = launch {
                store.saveNow()
            }
        }
        .onChange(of: videoEnabled) { updatePlayback() }
        .onChange(of: reduceMotion) { updatePlayback() }
    }

    private func startVideo() {
        let next = VideoRotation.next(after: recentVideo)
        recentVideo = next.rawValue
        video.load(next)
        updatePlayback()
    }

    private func updatePlayback() {
        if videoEnabled, !reduceMotion, scenePhase == .active {
            video.play()
        } else {
            video.pause()
        }
    }

    /// The showcase only makes sense with a moving video; VoiceOver users get the content at once.
    private func startReveal() {
        let skip = ProcessInfo.processInfo.arguments.contains("-skipLaunchReveal")
            || !videoEnabled || reduceMotion || voiceOverEnabled
        if skip {
            launchReveal.reveal()
        } else {
            launchReveal.start()
        }
    }

    private func startSoundtrack() {
        guard soundtrackEnabled, !audio.isPlaying(.soundtrack) else { return }
        audio.play(.soundtrack)
    }
}
