import AVFoundation
import Observation
import OSLog

@Observable
final class BackgroundVideoController {
    let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private(set) var currentVideo: BackgroundVideo?
    private let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "video")

    init() {
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.allowsExternalPlayback = false
    }

    func load(_ video: BackgroundVideo) {
        guard currentVideo != video else { return }
        guard let url = video.url else {
            logger.error("Background video \(video.rawValue, privacy: .public) is missing from the bundle")
            return
        }
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        currentVideo = video
    }

    func play() {
        player.play()
    }

    func pause() {
        player.pause()
    }
}
