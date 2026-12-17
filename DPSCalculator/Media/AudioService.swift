import AVFoundation
import Observation
import OSLog

enum SoundEffect: String {
    case soundtrack = "precinct-siege-sample"
    case lootDrop = "loot-drop-epic"

    var volume: Float {
        switch self {
        case .soundtrack: 0.2
        case .lootDrop: 0.15
        }
    }
}

@Observable
final class AudioService {
    @ObservationIgnored private var players: [SoundEffect: AVAudioPlayer] = [:]
    @ObservationIgnored private var pendingPlays: [SoundEffect: Task<Void, Never>] = [:]
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "audio")

    /// `.ambient` mixes with the player's own music and respects the silent switch.
    ///
    /// The session is activated before every sound, since an interruption deactivates it again.
    private func prepareSession() async -> Bool {
        do {
            if !sessionConfigured {
                try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
                sessionConfigured = true
            }
            if #available(iOS 27.0, *) {
                guard try await AVAudioSession.sharedInstance().activate(options: []) else {
                    logger.error("Audio session activation was declined")
                    return false
                }
            } else {
                try await Self.activateSessionOffMainThread()
            }
            return true
        } catch {
            logger.error("Audio session setup failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    @concurrent
    nonisolated private static func activateSessionOffMainThread() async throws {
        try AVAudioSession.sharedInstance().setActive(true)
    }

    func isPlaying(_ effect: SoundEffect) -> Bool {
        pendingPlays[effect] != nil || players[effect]?.isPlaying ?? false
    }

    func play(_ effect: SoundEffect) {
        guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "mp3") else {
            logger.error("Sound \(effect.rawValue, privacy: .public) is missing from the bundle")
            return
        }
        pendingPlays[effect]?.cancel()
        pendingPlays[effect] = Task {
            let sessionReady = await prepareSession()
            // stop() or a newer play() of this effect cancelled this one while it was starting.
            guard !Task.isCancelled else { return }
            guard sessionReady else {
                pendingPlays[effect] = nil
                return
            }
            do {
                let player = try await Self.startPlayer(url: url, volume: effect.volume)
                guard !Task.isCancelled else {
                    player.stop()
                    return
                }
                pendingPlays[effect] = nil
                players[effect] = player
            } catch {
                pendingPlays[effect] = nil
                logger.error("Playing \(effect.rawValue, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// `play()` activates the session again by itself and blocks while it does, so it runs off the
    /// main thread as well.
    @concurrent
    nonisolated private static func startPlayer(url: URL, volume: Float) async throws -> sending AVAudioPlayer {
        let player = try AVAudioPlayer(contentsOf: url)
        player.volume = volume
        player.play()
        return player
    }

    func stop(_ effect: SoundEffect) {
        pendingPlays[effect]?.cancel()
        pendingPlays[effect] = nil
        players[effect]?.stop()
        players[effect] = nil
    }
}
