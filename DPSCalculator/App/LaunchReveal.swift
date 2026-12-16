import Observation
import SwiftUI

/// Cold-start choreography: the background video plays on its own for a few seconds, then the
/// calculator panels fade and slide in one after another. Lives for the whole process, so it
/// only runs once per cold start, not on every tab switch.
@Observable
final class LaunchReveal {
    static let showcaseDuration: Duration = .seconds(3)

    private(set) var isRevealed = false
    @ObservationIgnored private var pending: Task<Void, Never>?

    func start(after delay: Duration = showcaseDuration) {
        guard !isRevealed, pending == nil else { return }
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.reveal()
        }
    }

    func reveal() {
        pending?.cancel()
        pending = nil
        isRevealed = true
    }
}

private struct RevealOnLaunch: ViewModifier {
    let order: Int
    @Environment(LaunchReveal.self) private var launchReveal
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let revealed = launchReveal.isRevealed
        content
            .opacity(revealed ? 1 : 0)
            .offset(y: revealed || reduceMotion ? 0 : 36)
            .animation(
                reduceMotion
                    ? .easeOut(duration: 0.25)
                    : .spring(duration: 0.7, bounce: 0.12).delay(Double(order) * 0.09),
                value: revealed
            )
            .accessibilityHidden(!revealed)
    }
}

extension View {
    /// Hidden until the launch showcase ends; `order` staggers the entrance top to bottom.
    func revealOnLaunch(order: Int) -> some View {
        modifier(RevealOnLaunch(order: order))
    }
}
