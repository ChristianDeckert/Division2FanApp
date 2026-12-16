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
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private let logger = Logger(subsystem: "com.christiandeckertapps.dpscalculator", category: "audio")

    /// `.ambient` mixes with the player's own music and respects the silent switch.
    private func configureSessionIfNeeded() {
        guard !sessionConfigured else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
            sessionConfigured = true
        } catch {
            logger.error("Audio session setup failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func isPlaying(_ effect: SoundEffect) -> Bool {
        players[effect]?.isPlaying ?? false
    }

    func play(_ effect: SoundEffect) {
        configureSessionIfNeeded()
        guard let url = Bundle.main.url(forResource: effect.rawValue, withExtension: "mp3") else {
            logger.error("Sound \(effect.rawValue, privacy: .public) is missing from the bundle")
            return
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = effect.volume
            player.play()
            players[effect] = player
        } catch {
            logger.error("Playing \(effect.rawValue, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func stop(_ effect: SoundEffect) {
        players[effect]?.stop()
        players[effect] = nil
    }
}
