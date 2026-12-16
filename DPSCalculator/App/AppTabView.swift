import SwiftUI

struct AppTabView: View {
    @Environment(BackgroundVideoController.self) private var video
    @Environment(LaunchReveal.self) private var launchReveal
    @AppStorage(SettingsKey.videoEnabled) private var videoEnabled = true

    var body: some View {
        TabView {
            Tab {
                NavigationStack {
                    CalculatorScreen()
                        .containerBackground(for: .navigation) { backdrop }
                }
                .opaqueTabBarBeforeLiquidGlass()
            } label: {
                Label { Text("Calculator") } icon: { Image(systemName: "scope") }
            }
            Tab {
                NavigationStack {
                    MapScreen()
                        .containerBackground(for: .navigation) { backdrop }
                }
                .opaqueTabBarBeforeLiquidGlass()
            } label: {
                Label { Text("Map") } icon: { Image(systemName: "map") }
            }
            Tab {
                NavigationStack {
                    IntelScreen()
                        .containerBackground(for: .navigation) { backdrop }
                }
                .opaqueTabBarBeforeLiquidGlass()
            } label: {
                Label { Text("Intel") } icon: { Image(systemName: "info.circle") }
            }
        }
    }

    /// The TabView paints an opaque background, so the shared video is drawn as each
    /// navigation container's background instead of relying on transparency.
    private var backdrop: some View {
        VideoBackdrop(controller: video, isEnabled: videoEnabled, isShowcasing: !launchReveal.isRevealed)
            .animation(.easeInOut(duration: 0.8), value: launchReveal.isRevealed)
    }
}

private extension View {
    /// Before iOS 26 the tab bar gets an opaque dark background so its labels never sit on the
    /// video; the iOS 26 Liquid Glass tab bar handles legibility itself.
    @ViewBuilder
    func opaqueTabBarBeforeLiquidGlass() -> some View {
        if #available(iOS 26, *) {
            self
        } else {
            toolbarBackground(Color.hudPanel, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
        }
    }
}
