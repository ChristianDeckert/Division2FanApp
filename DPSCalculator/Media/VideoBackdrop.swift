import AVFoundation
import SwiftUI
import UIKit

/// Full-screen video behind everything, dimmed so it reads as atmosphere. Text never sits
/// directly on it; panels and chips carry their own backgrounds.
struct VideoBackdrop: View {
    let controller: BackgroundVideoController
    let isEnabled: Bool
    /// Lighter dimming while nothing is drawn on top (the cold-start showcase).
    var isShowcasing = false

    var body: some View {
        ZStack {
            Color.black
            if isEnabled {
                PlayerLayerView(player: controller.player)
            }
            Color.black.opacity(isShowcasing ? Theme.showcaseDimming : Theme.videoDimming)
            LinearGradient(
                colors: [.black.opacity(0.1), .black.opacity(0.35), .black.opacity(0.75)],
                startPoint: .top,
                endPoint: .bottom
            )
            .opacity(isShowcasing ? 0.4 : 1)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.videoGravity = .resizeAspectFill
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: PlayerUIView, context: Context) {
        view.playerLayer.player = player
    }
}

private final class PlayerUIView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        guard let layer = layer as? AVPlayerLayer else {
            preconditionFailure("layerClass is AVPlayerLayer")
        }
        return layer
    }
}
